// Shared one-shot Schedule actions - used by BOTH the Schedule rollout
// tab's own buttons (uiRollout.pde's own drawScheduleActivitiesTab()/
// drawScheduleSelectedActivityTab()) and the top menu bar's new
// "Schedule" tab (uiMenuBar.pde/actions.pde), so the two entry points
// can never drift out of sync with each other - each function here is
// exactly the logic that used to live inline in uiRollout.pde's own
// click handlers, moved out rather than rewritten, with uiRollout.pde's
// own handlers now calling these instead of duplicating them.
//
// Each operates on UI_rollout's own "currently selected" Activity/WBS
// pointers (currentActivityIndex/currentWbsNodeIndex/
// currentScheduleSelectionKind) - the same implicit-selection model
// Edit's own "Clone Selection (Identical)" menu item already uses for
// Select3D's current selection, rather than taking an explicit argument
// no menu item has any way to supply.
//
// A rollout button simply doesn't draw itself when its own guard fails
// (e.g. "New Child WBS" only appears once some WBS node is selected); a
// menu item has no "hide" equivalent, so each guard below instead prints
// a short displayDirective() explaining why nothing happened - the same
// feedback shape undoScheduleChange()/redoScheduleChange()
// (undoRedoSchedule.pde) already use at their own history-boundary
// no-op.
//
// SECOND SECTION, further down: field-setting/Reparent/Link actions -
// Activity Name/Status/Completion/dates, WBS Code/Name, WBS Reparent,
// Add Link, Remove Link. These still have no PLAIN menu item (a menu
// click supplies no text/number/target, and nothing else in this app's
// menu bar works that way either - see uiMenuBar.pde's own Items), but
// ARE reachable from the command line/scripts (runScriptDispatch.pde's
// own matchFirstToken tier - putAction(), below each one's own comment,
// registers a single-token name like "SetActivityName" specifically so
// every later token becomes that action's own args[1..], since the
// tokenizer's other two match tiers only ever pass through exactly one
// trailing word as a value - see runScriptDispatch.pde's own
// matchTrailingWordRemoved() comment on why that doesn't fit free text).
// Each one's own actions.pde wrapper parses args and reports a usage
// error (printError); the function here does the actual guard+write,
// same split of responsibility putValueAction() (actions.pde) already
// uses for every other command-line-settable field.

void scheduleCreateRootWbs () {
  int created = allWbsNodes.create("", "New WBS", -1);
  UI_rollout.currentWbsNodeIndex = created;
  UI_rollout.currentScheduleSelectionKind = "wbs";
  UI_rollout.revise();
}

void scheduleCreateChildWbsUnderCurrent () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num;
  if (!hasCurrentWbs) {
    displayDirective("New Child WBS: select a WBS node first.");
    return;
  }

  int created = allWbsNodes.create("", "New WBS", UI_rollout.currentWbsNodeIndex);
  UI_rollout.scheduleExplorerExpandedKeys.add("wbs:" + UI_rollout.currentWbsNodeIndex); // reveal the new child immediately, same reasoning as the "No WBS" bucket being auto-shown once non-empty
  UI_rollout.currentWbsNodeIndex = created;
  UI_rollout.currentScheduleSelectionKind = "wbs";
  UI_rollout.revise();
}

void scheduleCreateActivityUnderCurrentSelection () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num;
  int wbsForNewActivity = (UI_rollout.currentScheduleSelectionKind.equals("wbs") && hasCurrentWbs) ? UI_rollout.currentWbsNodeIndex : -1;

  int created = allActivities.create("New Activity", wbsForNewActivity);
  if (wbsForNewActivity >= 0) UI_rollout.scheduleExplorerExpandedKeys.add("wbs:" + wbsForNewActivity);
  UI_rollout.currentActivityIndex = created;
  UI_rollout.currentScheduleSelectionKind = "activity";
  UI_rollout.revise();
}

// Tombstone-delete (Activities.markDeleted(), activities.pde) - NOT
// Purge, see schedulePurgeDeletedActivities() below for that. Resets
// currentActivityIndex/currentScheduleSelectionKind afterward since n no
// longer appears anywhere the Schedule tab's own tree would let a person
// click back onto it.
void scheduleDeleteCurrentActivity () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    displayDirective("Delete Activity: select an Activity first.");
    return;
  }

  allActivities.markDeleted(n); // wraps its own begin/endScheduleChange() (activities.pde)
  UI_rollout.currentActivityIndex = -1;
  UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.revise();
}

// By-index reselect, the command-line/script-only counterpart to
// clicking an "activity" row in the Schedule tab's own explorer tree
// (uiRollout.pde's drawScheduleExplorerRows() click handler, just above
// this file's own header comment) - sets exactly what that click sets
// (currentActivityIndex/currentScheduleSelectionKind), nothing more.
// Added because no earlier command could do this at all: every script-
// level Activity/WBS field-setter (SetActivityName, AddLink, Set
// Baseline 1, ...) acts on "whichever Activity is currently selected",
// and the ONLY things that ever changed that selection were New
// Activity/New Root WBS/New Child WBS themselves (each one auto-
// selecting the thing it just created) - so a script that wanted to go
// back and edit an EARLIER Activity, once a later one had been created,
// previously had no way to do it at all.
void scheduleSelectActivityByIndex (int n) {
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    displayDirective("Select Activity: " + n + " is not a valid Activity index (0.." + max(0, allActivities.num - 1) + ").");
    return;
  }
  UI_rollout.currentActivityIndex = n;
  UI_rollout.currentScheduleSelectionKind = "activity";
  UI_rollout.revise();
}

// Same idea as scheduleSelectActivityByIndex just above, for WBS nodes -
// also lets a later "New Activity" attach under an earlier WBS node
// again (scheduleCreateActivityUnderCurrentSelection above only parents
// the new Activity when currentScheduleSelectionKind.equals("wbs")), not
// just "edit the WBS node's own Code/Name fields again". No isDeleted()
// guard here, unlike the Activity version above: allWbsNodes.removeAt()
// (used by scheduleRemoveWbsNode, further down) actually shortens the
// array and shifts later indices down, rather than leaving a tombstone
// the way Activities' own markDeleted()/allActivities.num do, so a
// plain bounds check is already exact.
void scheduleSelectWbsNodeByIndex (int n) {
  if (n < 0 || n >= allWbsNodes.num) {
    displayDirective("Select WBS: " + n + " is not a valid WBS index (0.." + max(0, allWbsNodes.num - 1) + ").");
    return;
  }
  UI_rollout.currentWbsNodeIndex = n;
  UI_rollout.currentScheduleSelectionKind = "wbs";
  UI_rollout.revise();
}

// Promotes n's own child WbsNodes and any directly-assigned Activities
// up to n's own former parent rather than cascading the delete downward
// (wbsNodes.pde's own removeAt() header comment).
void scheduleDeleteCurrentWbs () {
  int n = UI_rollout.currentWbsNodeIndex;
  if (n < 0 || n >= allWbsNodes.num) {
    displayDirective("Delete WBS: select a WBS node first.");
    return;
  }

  allWbsNodes.removeAt(n); // wraps its own begin/endScheduleChange() (wbsNodes.pde)
  UI_rollout.currentWbsNodeIndex = -1;
  UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.scheduleReparentingWbs = false;
  UI_rollout.revise();
}

// The explicit, user-triggered action the "Manual purge" decision called
// for (activities.pde's own header comment on why tombstone+purge is
// deliberately two separate steps, the second never automatic). No
// confirmation dialog - purgeDeleted() already wraps its own write in
// beginScheduleChange()/endScheduleChange(), so Ctrl+Z undoes a purge
// the same as any other Schedule edit, immediately after - same
// established convention as every other destructive action in this app.
void schedulePurgeDeletedActivities () {
  int deletedCount = 0;
  for (int a = 0; a < allActivities.num; a++) if (allActivities.isDeleted(a)) deletedCount++;
  if (deletedCount == 0) {
    displayDirective("Purge Deleted Activities: nothing to purge.");
    return;
  }

  allActivities.purgeDeleted();
  // Every surviving Activity's own index may have shifted (purgeDeleted()'s
  // own compaction) - WbsNodes is untouched by it, so only the Activity-
  // side pointer needs clearing here.
  UI_rollout.currentActivityIndex = -1;
  if (UI_rollout.currentScheduleSelectionKind.equals("activity")) UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.revise();
}

// Puts the currently-selected Activity on hold as of the project's own
// current scheduleAsOfDate - same "no separate date to pass" shape
// scheduleSyncShadingToAsOfDate()/the Select All In Progress/Completed/
// Not Started commands already use. Starts a FRESH hold interval
// (Activities.setSuspendDate()/setResumeDate(), activities.pde's own
// header comment on suspendDate/resumeDate for why only the most
// recent interval survives): refuses outright if this Activity is
// already on hold, or already actually finished (actualFinish set) -
// an already-finished Activity has nothing left to pause.
void schedulePutActivityOnHold () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    displayDirective("Put Activity On Hold: select an Activity first.");
    return;
  }
  if (allActivities.getActualFinish(n) != 0) {
    displayDirective("Put Activity On Hold: this Activity is already finished.");
    return;
  }
  if (allActivities.isCurrentlyOnHold(n)) {
    displayDirective("Put Activity On Hold: this Activity is already on hold.");
    return;
  }

  beginScheduleChange();
  allActivities.setSuspendDate(n, scheduleAsOfDate);
  allActivities.setResumeDate(n, 0); // fresh interval, open-ended until Resume closes it off
  endScheduleChange();
  UI_rollout.revise();
}

// Resumes the currently-selected Activity as of the project's own
// current scheduleAsOfDate, closing off the hold interval
// schedulePutActivityOnHold() above started, and pushes this
// Activity's own Planned Finish out by however long it sat held
// (design decision: a hold shifts the remaining work out rather than
// leaving Finish where it was, same "the paused time has to go
// somewhere" reasoning P6's own Suspend/Resume Date pair uses) -
// Planned Start, Actual Start/Finish and the two Baselines are left
// untouched; only Finish moves. Refuses outright if this Activity
// isn't currently on hold at all. heldDays is clamped at 0 rather than
// going negative in the (should-never-happen-in-the-UI, but reachable
// from a script) case where the As-Of Date was wound backward in
// between Hold and Resume - resuming before the hold even started
// can't shrink the schedule.
void scheduleResumeActivity () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    displayDirective("Resume Activity: select an Activity first.");
    return;
  }
  if (!allActivities.isCurrentlyOnHold(n)) {
    displayDirective("Resume Activity: this Activity is not currently on hold.");
    return;
  }

  float heldDays = max(0, scheduleAsOfDate - allActivities.getSuspendDate(n));

  beginScheduleChange();
  allActivities.setResumeDate(n, scheduleAsOfDate);
  allActivities.setScheduleFinish(n, allActivities.getScheduleFinish(n) + heldDays);
  endScheduleChange();
  UI_rollout.revise();
}

// =============================================================================
// Field-setting / Reparent / Link actions - this file's own header
// comment, "SECOND SECTION". Shared by uiRollout.pde's own text/Spinner
// commit handlers and the command-line actions registered in actions.pde.
// =============================================================================

void scheduleSetActivityName (String name) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityName: select an Activity first.");
    return;
  }
  beginScheduleChange();
  allActivities.setName(n, name);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetActivityStatus (String status) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityStatus: select an Activity first.");
    return;
  }
  beginScheduleChange();
  allActivities.setStatus(n, status);
  endScheduleChange();
  UI_rollout.revise();
}

// No range validation here - Activities.setCompletion() (activities.pde)
// already clamps to 0..1 on write, same "clamp rather than reject"
// policy Phase Ratio's own setter uses.
void scheduleSetActivityCompletion (float completion) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityCompletion: select an Activity first.");
    return;
  }
  beginScheduleChange();
  allActivities.setCompletion(n, completion);
  endScheduleChange();
  UI_rollout.revise();
}

// Parses "yyyy-MM-dd" (or longer, "yyyy-MM-ddT...") the same way
// importP6xml.pde's own p6xmlParseDateToDays() does, plus "clear"/"none"/
// empty as an explicit reset to 0 (Activities' own "not set" sentinel -
// activities.pde's own header comment) - unlike p6xmlParseDateToDays()
// (which folds "unparseable" and "0" into the same return value, fine
// for a tolerant file importer), this returns a distinct sentinel
// (Integer.MIN_VALUE) for genuinely bad input, so a command-line typo
// gets a real error instead of silently clearing the date.
static final int SCHEDULE_DATE_ARG_INVALID = Integer.MIN_VALUE;

int scheduleParseDateArgOrClear (String raw) {
  if (raw == null) return SCHEDULE_DATE_ARG_INVALID;
  String trimmed = raw.trim();
  if (trimmed.length() == 0 || trimmed.equalsIgnoreCase("clear") || trimmed.equalsIgnoreCase("none")) return 0;
  if (trimmed.length() < 10) return SCHEDULE_DATE_ARG_INVALID;
  try {
    int year = Integer.parseInt(trimmed.substring(0, 4));
    int month = Integer.parseInt(trimmed.substring(5, 7));
    int day = Integer.parseInt(trimmed.substring(8, 10));
    return allActivities.daysFromYMD(year, month, day);
  }
  catch (Exception e) {
    return SCHEDULE_DATE_ARG_INVALID;
  }
}

void scheduleSetActivityPlannedStart (String dateOrClear) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityPlannedStart: select an Activity first.");
    return;
  }
  int days = scheduleParseDateArgOrClear(dateOrClear);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("SetActivityPlannedStart: invalid date \"" + dateOrClear + "\" - use yyyy-MM-dd, or \"clear\".");
    return;
  }
  beginScheduleChange();
  allActivities.setScheduleStart(n, days);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetActivityPlannedFinish (String dateOrClear) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityPlannedFinish: select an Activity first.");
    return;
  }
  int days = scheduleParseDateArgOrClear(dateOrClear);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("SetActivityPlannedFinish: invalid date \"" + dateOrClear + "\" - use yyyy-MM-dd, or \"clear\".");
    return;
  }
  beginScheduleChange();
  allActivities.setScheduleFinish(n, days);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetActivityActualStart (String dateOrClear) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityActualStart: select an Activity first.");
    return;
  }
  int days = scheduleParseDateArgOrClear(dateOrClear);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("SetActivityActualStart: invalid date \"" + dateOrClear + "\" - use yyyy-MM-dd, or \"clear\".");
    return;
  }
  beginScheduleChange();
  allActivities.setActualStart(n, days);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetActivityActualFinish (String dateOrClear) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityActualFinish: select an Activity first.");
    return;
  }
  int days = scheduleParseDateArgOrClear(dateOrClear);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("SetActivityActualFinish: invalid date \"" + dateOrClear + "\" - use yyyy-MM-dd, or \"clear\".");
    return;
  }
  beginScheduleChange();
  allActivities.setActualFinish(n, days);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetWbsCode (String code) {
  int n = UI_rollout.currentWbsNodeIndex;
  if (n < 0 || n >= allWbsNodes.num) {
    printError("SetWbsCode: select a WBS node first.");
    return;
  }
  beginScheduleChange();
  allWbsNodes.setCode(n, code);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetWbsName (String name) {
  int n = UI_rollout.currentWbsNodeIndex;
  if (n < 0 || n >= allWbsNodes.num) {
    printError("SetWbsName: select a WBS node first.");
    return;
  }
  beginScheduleChange();
  allWbsNodes.setName(n, name);
  endScheduleChange();
  UI_rollout.revise();
}

// newParentIndex: -1 for root, else another WbsNode's own index.
// allWbsNodes.reparent() (wbsNodes.pde) itself refuses a move that would
// make the current node its own ancestor (returns false, nothing
// written) - reported here rather than silently doing nothing, an
// improvement over the rollout panel's own click handler this replaces,
// which had no way to surface that refusal to the person at all.
void scheduleReparentCurrentWbs (int newParentIndex) {
  int n = UI_rollout.currentWbsNodeIndex;
  if (n < 0 || n >= allWbsNodes.num) {
    printError("ReparentWbs: select a WBS node first.");
    return;
  }
  boolean ok = allWbsNodes.reparent(n, newParentIndex);
  if (!ok) {
    printError("ReparentWbs: refused (target not found, or would make this WBS node its own ancestor).");
    return;
  }
  UI_rollout.scheduleReparentingWbs = false;
  UI_rollout.revise();
}

// Validates typeRaw against links.pde's own FS/SS/FF/SF vocabulary
// (case-insensitive) - UNLIKE importP6xml.pde's own p6xmlRelationshipType()
// (which tolerantly defaults an unrecognized P6 file value to "FS" rather
// than reject the whole import), a command-line value is something the
// person just typed, so a typo is reported back rather than silently
// substituted.
String scheduleNormalizeLinkType (String typeRaw) {
  if (typeRaw == null) return null;
  String t = typeRaw.toUpperCase();
  if (t.equals("FS") || t.equals("SS") || t.equals("FF") || t.equals("SF")) return t;
  return null;
}

// isFromCurrent: true = the currently-selected Activity is the
// predecessor (current -> targetActivityIndex); false = the reverse.
// Mirrors the rollout's own "+ Add Link" panel exactly (uiRollout.pde),
// just taking its 4 inputs as plain parameters instead of reading them
// off this.pendingLinkTargetActivity/pendingLinkIsFromCurrent/
// pendingLinkType/pendingLinkLag.
void scheduleAddLinkFromCurrentActivity (int targetActivityIndex, boolean isFromCurrent, String typeRaw, float lagDays) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("AddLink: select an Activity first.");
    return;
  }
  if (targetActivityIndex < 0 || targetActivityIndex >= allActivities.num || allActivities.isDeleted(targetActivityIndex) || targetActivityIndex == n) {
    printError("AddLink: invalid target Activity index " + targetActivityIndex + ".");
    return;
  }
  String type = scheduleNormalizeLinkType(typeRaw);
  if (type == null) {
    printError("AddLink: type must be one of FS/SS/FF/SF, not \"" + typeRaw + "\".");
    return;
  }

  // "from"/"to" named fromActivity/toActivity, not from/to - Processing
  // 4.5.x's own preprocessor treats bare "to" as a reserved word (used
  // by its own new range-literal syntax), so a local variable named
  // "to" fails to parse there even though it compiles fine under
  // Processing <=4.4.x; confirmed by actually building this file against
  // both generations (test/README.md's own two-generations-in-CI setup).
  int fromActivity = isFromCurrent ? n : targetActivityIndex;
  int toActivity = isFromCurrent ? targetActivityIndex : n;
  allLinks.create(fromActivity, toActivity, type, lagDays); // wraps its own begin/endScheduleChange() (links.pde)
  UI_rollout.scheduleAddingLink = false;
  UI_rollout.pendingLinkTargetActivity = -1;
  UI_rollout.revise();
}

void scheduleRemoveLinkAt (int linkIndex) {
  if (linkIndex < 0 || linkIndex >= allLinks.num) {
    printError("RemoveLink: invalid link index " + linkIndex + ".");
    return;
  }
  allLinks.removeAt(linkIndex); // wraps its own begin/endScheduleChange() (links.pde)
  UI_rollout.revise();
}

// =============================================================================
// Linked Objects (scheduleLinking.pde) - the Selected Activity tab's own
// "Link Current Selection" button (uiRollout.pde's own
// drawScheduleSelectedActivityTab()) and this file's own "Link Current
// Selection"/"UnlinkObject" actions below both call through here, same
// "one function behind the button, the panel field, and the command
// line" shape every other Schedule action in this file already follows.
//
// Links WHATEVER is currently selected in the 3D scene
// (currentExtraParamsSelectionList(), extraParamsSelection.pde - the
// same selection Bulk Edit/Assign Missing already act on) to the
// currently selected Activity. No per-target parameter of its own to
// stage (scheduleLinking.pde's own setLinkedActivityForTarget() takes
// nothing beyond which Activity), so - unlike AddLink/AssignResource,
// each of which needs a target/type/lag or a resource/units a menu
// click can't supply - this needs no command-line-only args at all and
// is a plain, no-argument menu item, same shape "New Activity" already
// is. Returns how many targets it actually linked (0 both when nothing
// is selected and when no Activity is - same "report back the count"
// shape scheduleSyncShadingToActivities() above already returns).
int scheduleLinkCurrentSelectionToCurrentActivity () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("Link Current Selection: select an Activity first.");
    return 0;
  }
  ArrayList<ExtraParamsSelectionTarget> targets = currentExtraParamsSelectionList();
  for (ExtraParamsSelectionTarget target : targets) {
    setLinkedActivityForTarget(target, n);
  }
  return targets.size();
}

// =============================================================================
// "Auto Link And Activity From Selected Faces" - collapses "New Activity" +
// "Link Current Selection" above into one command, scoped to the 'face'
// category of the current 3D selection only (Select3D.faceSelection), and
// groups the selected faces into clusters first rather than producing one
// flat pile of unrelated Activities:
//
//  - Two selected faces are in the same cluster iff they share a vertex -
//    literally the same allPoints index appearing in both their own
//    nodes[] arrays (the one notion of "shared vertex" this app's own
//    geometry already uses everywhere else - see Faces.getRawVertices()'s
//    own header comment on nodes[] being indices into the shared
//    allPoints pool, not each face's own private coordinates), never mere
//    coincident coordinates. Clusters are the connected components of
//    that adjacency over the CURRENTLY SELECTED faces only - an
//    unselected face that happens to share a vertex never pulls anything
//    into a cluster, and never merges two clusters together.
//  - A cluster of 2+ faces gets ONE new container WBS node (attached
//    under whichever WBS node is currently selected, same
//    "wbsForNewActivity" rule scheduleCreateActivityUnderCurrentSelection()
//    above already uses for "New Activity"), a parent Activity under that
//    WBS node (purely organizational - never itself linked to any face),
//    and one child Activity per face in the cluster, each attached to
//    that same WBS node AND linked to its own face.
//  - A cluster of exactly 1 face (a face sharing no vertex with any OTHER
//    selected face) gets no WBS node and no parent - just its own single
//    Activity, attached under the currently selected WBS node same as any
//    other "New Activity", linked to that one face.
//  - Every new Activity's own name is auto-derived from that face's real
//    geometry: orientation/inclination (the exact Alpha/Beta convention
//    shadeViewport3D.pde's own per-face SkyMask already uses - Alpha = 90
//    - acos_ang(normal.z), Beta = atan2_ang(normal.y, normal.x) + 90 -
//    read through hoverOnStudyPose.pde's own
//    formatOrientationAndInclination(), so "Roof"/compass-direction/
//    offset reads exactly the way this app's own hover text already
//    does), its own area (Modify3D.polygonArea3D(), same m² unit
//    viewport3D.pde's own Face Area palette legend uses), and its own
//    center point converted to real-world lon/lat (reusing
//    exportGeojson.pde's own exportGeojsonPointToLonLatAlt() - the same
//    conversion every KML/GeoJSON export already applies to face
//    geometry). activityNameNumberDot() below, not nf() directly, for
//    every numeric field here since this is a persisted Activity NAME,
//    not transient UI text: nf()'s own decimal separator follows the
//    JVM's locale, which would be fatal for a name meant to read the
//    same on every machine (same reason land3D.pde's own Google Static
//    Maps link already uses its own nfDot() instead of nf() for lat/lon).
//
// A no-op (with a message, not an error) if no face is currently
// selected. Returns how many NEW ACTIVITIES were created (parent + child
// + singles - NOT counting the WBS container nodes themselves), same
// "report back the count" shape every other command in this file already
// returns.

// land3D.pde's own Terrain.nfDot() does exactly this but is a Terrain
// instance method with no reachable global instance - this is that same
// one-line fix (nf()'s own locale-dependent decimal separator forced back
// to a literal dot), copied rather than reached across classes for it.
String activityNameNumberDot (float v, int left, int right) {
  return nf(v, left, right).replace(",", ".");
}

String autoActivityNameForFace (int faceIndex) {
  float[][] verts = allFaces.getRawVertices(faceIndex);
  float[] normal = Modify3D.faceNormalUnit(verts);
  float area = Modify3D.polygonArea3D(verts, normal);

  float Alpha = 90 - funcs.acos_ang(normal[2]);
  float Beta = funcs.atan2_ang(normal[1], normal[0]) + 90;
  Beta = ((Beta % 360) + 360) % 360;

  float[] center = allFaces.getFaceCenter(faceIndex);
  float[] lonLatAlt = exportGeojsonPointToLonLatAlt(center[0], center[1], center[2]);

  return "Face " + faceIndex + ": " + formatOrientationAndInclination(Beta, Alpha) +
         ", " + activityNameNumberDot(area, 0, 2) + " m²" +
         " (" + activityNameNumberDot(lonLatAlt[1], 0, 5) + ", " + activityNameNumberDot(lonLatAlt[0], 0, 5) + ")";
}

// Connected components of "shares a vertex" (literally the same
// allPoints index, never mere coincident coordinates) over a set of
// selected entities, given ONLY their own nodes[] vertex-index arrays -
// a vertex->entities bucket map plus a plain BFS per unvisited start,
// same "adjacency by shared index, not coordinate" shape modify3D.pde's
// own coplanar-cluster BFS already uses, there keyed by shared EDGE
// rather than shared vertex. The shared core both
// clusterFacesBySharedVertex() (Faces) and
// clusterPolylinesBySharedVertex() (Polylines) build on below - both
// classes' own nodes[] fields have the exact same shape and the
// adjacency rule is identical either way, only WHERE each entity's own
// node list comes from differs. selectedEntityNodes[i] is the i'th
// selected entity's own nodes[] array; the returned clusters hold
// POSITIONS into selectedEntityNodes (0..length-1), not raw face/
// polyline indices - each wrapper below translates those back to real
// indices using its own selection array.
ArrayList<ArrayList<Integer>> clusterEntitiesBySharedVertex (int[][] selectedEntityNodes) {
  java.util.HashMap<Integer, ArrayList<Integer>> selPositionsByVertex = new java.util.HashMap<Integer, ArrayList<Integer>>();
  for (int i = 0; i < selectedEntityNodes.length; i++) {
    for (int vNo : selectedEntityNodes[i]) {
      selPositionsByVertex.computeIfAbsent(vNo, k -> new ArrayList<Integer>()).add(i);
    }
  }

  boolean[] visited = new boolean[selectedEntityNodes.length];
  ArrayList<ArrayList<Integer>> clusters = new ArrayList<ArrayList<Integer>>();

  for (int start = 0; start < selectedEntityNodes.length; start++) {
    if (visited[start]) continue;
    ArrayList<Integer> cluster = new ArrayList<Integer>();
    java.util.ArrayDeque<Integer> queue = new java.util.ArrayDeque<Integer>();
    queue.add(start);
    visited[start] = true;

    while (!queue.isEmpty()) {
      int i = queue.poll();
      cluster.add(i);
      for (int vNo : selectedEntityNodes[i]) {
        for (int neighborI : selPositionsByVertex.get(vNo)) {
          if (visited[neighborI]) continue;
          visited[neighborI] = true;
          queue.add(neighborI);
        }
      }
    }
    clusters.add(cluster);
  }

  return clusters;
}

ArrayList<ArrayList<Integer>> clusterFacesBySharedVertex (int[] selectedFaces) {
  int[][] nodesPerFace = new int[selectedFaces.length][];
  for (int i = 0; i < selectedFaces.length; i++) nodesPerFace[i] = allFaces.nodes[selectedFaces[i]];
  return clusterEntitiesBySharedVertex(nodesPerFace);
}

ArrayList<ArrayList<Integer>> clusterPolylinesBySharedVertex (int[] selectedPolylines) {
  int[][] nodesPerPolyline = new int[selectedPolylines.length][];
  for (int i = 0; i < selectedPolylines.length; i++) nodesPerPolyline[i] = allPolylines.nodes[selectedPolylines[i]];
  return clusterEntitiesBySharedVertex(nodesPerPolyline);
}

int scheduleAutoLinkAndActivityFromSelectedFaces () {
  int[] selectedFaces = Select3D.faceSelection;
  if (selectedFaces == null || selectedFaces.length == 0) {
    printError("Auto Link And Activity From Selected Faces: select at least one face first.");
    return 0;
  }

  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num && UI_rollout.currentScheduleSelectionKind.equals("wbs");
  int wbsForNewTopLevelNodes = hasCurrentWbs ? UI_rollout.currentWbsNodeIndex : -1;

  ArrayList<ArrayList<Integer>> clusters = clusterFacesBySharedVertex(selectedFaces);
  int createdCount = 0;

  for (ArrayList<Integer> cluster : clusters) {
    if (cluster.size() == 1) {
      int f = selectedFaces[cluster.get(0)];
      int activity = allActivities.create(autoActivityNameForFace(f), wbsForNewTopLevelNodes);
      setLinkedActivityForTarget(new ExtraParamsSelectionTarget("face", f), activity);
      createdCount++;
      continue;
    }

    int groupWbsNode = allWbsNodes.create("", "Group of " + cluster.size() + " Faces", wbsForNewTopLevelNodes);
    allActivities.create("Group of " + cluster.size() + " Faces", groupWbsNode);
    createdCount++;

    for (int fi : cluster) {
      int f = selectedFaces[fi];
      int childActivity = allActivities.create(autoActivityNameForFace(f), groupWbsNode);
      setLinkedActivityForTarget(new ExtraParamsSelectionTarget("face", f), childActivity);
      createdCount++;
    }
  }

  UI_rollout.revise();
  return createdCount;
}

// Sets (or rejects) the project-wide Production Rate
// (globalVariables.pde's own scheduleProductionRateM2PerDay) -
// "Draft Schedule From Selected Faces" below's own m²/day work-rate
// constant - the same field the Activities tab's own Spinner edits,
// just reachable from the command line/a script too, same reason
// scheduleSetAsOfDate() above has a command-line sibling for its own
// field.
void scheduleSetProductionRate (float m2PerDay) {
  if (m2PerDay <= 0) {
    printError("SetProductionRate: rate must be greater than 0.");
    return;
  }
  scheduleProductionRateM2PerDay = m2PerDay;
  UI_rollout.revise();
}

// Sets the project-wide Sequential Scheduling toggle
// (globalVariables.pde's own scheduleDraftScheduleSequential) - same
// command-line-sibling reasoning as scheduleSetProductionRate() just
// above.
void scheduleSetDraftScheduleSequential (boolean sequential) {
  scheduleDraftScheduleSequential = sequential;
  UI_rollout.revise();
}

// =============================================================================
// "Draft Schedule From Selected Faces" - the scheduling counterpart to
// "Auto Link And Activity From Selected Faces" above: given the SAME
// face selection and the SAME shared-vertex clustering
// (clusterFacesBySharedVertex() above), (re)schedules whichever
// Activity each selected face is ALREADY linked to (via
// setLinkedActivityForTarget()/linkedActivityIndexForTarget(), however
// that link was made - normally the command above, but not required to
// be), using the project-wide work-rate constant
// (scheduleProductionRateM2PerDay, m²/day, globalVariables.pde) to turn
// each Activity's own linked face's area into a duration in days:
// durationDays = ceil(area / rate).
//
// scheduleDraftScheduleSequential (globalVariables.pde - see its own
// declaration comment) picks between two modes:
//  - true (the default): a single crew working through every
//    schedulable Activity IN SELECTION ORDER, back-to-back - each one's
//    own scheduleStart is the previous one's own scheduleFinish (the
//    very first one starts at the anchor date below), so total project
//    time grows with total selected area, the same way one real crew's
//    calendar would.
//  - false: every schedulable Activity gets its own duration the same
//    way, but they all share the SAME scheduleStart (the anchor date)
//    and finish independently - as if every face had its own crew.
//
// The anchor date for the very first (or, in parallel mode, every)
// Activity is the Schedule tab's own As-Of Date (scheduleAsOfDate) when
// it's set, falling back to today's real-world date when it's 0 ("not
// set", same convention every other date field here uses).
//
// A cluster of 2+ faces also gets its own PARENT Activity rolled up
// (its own scheduleStart/scheduleFinish set to the min start / max
// finish across that cluster's own child Activities just scheduled) -
// found by findGroupParentActivityNotAmong() below, so a parent created
// any other way (or none at all) is simply skipped, not an error.
//
// A face that's selected but not currently linked to any Activity is
// silently skipped (nothing to schedule) - this command schedules
// existing links, it never creates one (that's the command above's own
// job). A no-op (with a message, not an error) if no face is currently
// selected, or if the Production Rate isn't a positive number. Returns
// how many Activities were actually (re)scheduled (child/single
// Activities only - a cluster's own parent rollup, if any, isn't
// counted, same "don't count the organizational wrapper" convention the
// command above already uses for its own WBS container nodes).
int scheduleDraftScheduleFromSelectedFaces () {
  int[] selectedFaces = Select3D.faceSelection;
  if (selectedFaces == null || selectedFaces.length == 0) {
    printError("Draft Schedule From Selected Faces: select at least one face first.");
    return 0;
  }
  if (scheduleProductionRateM2PerDay <= 0) {
    printError("Draft Schedule From Selected Faces: Production Rate must be greater than 0.");
    return 0;
  }

  float anchorDay = (scheduleAsOfDate != 0) ? scheduleAsOfDate : allActivities.daysFromYMD(year(), month(), day());
  float cursor = anchorDay;
  int scheduledCount = 0;

  ArrayList<ArrayList<Integer>> clusters = clusterFacesBySharedVertex(selectedFaces);

  beginScheduleChange();

  for (ArrayList<Integer> cluster : clusters) {
    ArrayList<Integer> clusterActivities = new ArrayList<Integer>(); // this cluster's own child/single Activities, in order, for the parent rollup below

    for (int fi : cluster) {
      int f = selectedFaces[fi];
      int activity = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("face", f));
      if (activity < 0 || activity >= allActivities.num || allActivities.isDeleted(activity)) continue; // not linked (or stale) - nothing to schedule

      float[][] verts = allFaces.getRawVertices(f);
      float area = Modify3D.polygonArea3D(verts, Modify3D.faceNormalUnit(verts));
      int durationDays = ceil(area / scheduleProductionRateM2PerDay);

      float start = scheduleDraftScheduleSequential ? cursor : anchorDay;
      float finish = start + durationDays;

      allActivities.setScheduleStart(activity, start);
      allActivities.setScheduleFinish(activity, finish);

      if (scheduleDraftScheduleSequential) cursor = finish;

      clusterActivities.add(activity);
      scheduledCount++;
    }

    if (clusterActivities.size() >= 2) {
      int parent = findGroupParentActivityNotAmong(clusterActivities);
      if (parent >= 0) {
        float minStart = allActivities.scheduleStart[clusterActivities.get(0)];
        float maxFinish = allActivities.scheduleFinish[clusterActivities.get(0)];
        for (int a : clusterActivities) {
          minStart = min(minStart, allActivities.scheduleStart[a]);
          maxFinish = max(maxFinish, allActivities.scheduleFinish[a]);
        }
        allActivities.setScheduleStart(parent, minStart);
        allActivities.setScheduleFinish(parent, maxFinish);
      }
    }
  }

  endScheduleChange();
  UI_rollout.revise();

  if (scheduledCount == 0) {
    // Selection and rate were both valid, but every selected face fell
    // through the "not linked (or stale)" continue above - the most
    // common cause by far being faces that were just selected on a
    // fresh primitive (House2, a sphere/box, ...) and never run through
    // "Auto Link And Activity From Selected Faces" first, so there's no
    // Activity yet for this command to (re)schedule. Without this
    // message the command looks like it silently does nothing.
    printError("Draft Schedule From Selected Faces: none of the selected faces are linked to an Activity yet - run \"Auto Link And Activity From Selected Faces\" first.");
  }

  return scheduledCount;
}

// The parent Activity for a cluster of 2+ child Activities created by
// "Auto Link And Activity From Selected Faces" above: the one OTHER
// Activity sharing the same WBS node as every Activity in
// clusterActivities, that isn't itself one of them. Returns -1 if the
// children don't actually share a single common WBS node, or if there's
// no such "other" Activity (0, or 2+ ambiguous candidates) - a parent
// created any other way, or none at all, is simply not rolled up, not
// an error.
int findGroupParentActivityNotAmong (ArrayList<Integer> clusterActivities) {
  int wbsNode = allActivities.wbsNodeIndex[clusterActivities.get(0)];
  if (wbsNode < 0) return -1;
  for (int a : clusterActivities) {
    if (allActivities.wbsNodeIndex[a] != wbsNode) return -1; // not all sharing one WBS node - can't identify a single parent this way
  }

  int found = -1;
  for (int n = 0; n < allActivities.num; n++) {
    if (allActivities.isDeleted(n)) continue;
    if (allActivities.wbsNodeIndex[n] != wbsNode) continue;
    if (clusterActivities.contains(n)) continue;
    if (found >= 0) return -1; // more than one candidate - ambiguous, skip rather than guess
    found = n;
  }
  return found;
}

// =============================================================================
// "Auto Link And Activity From Selected Polylines" / "Draft Schedule From
// Selected Polylines" - the exact structural mirror of the two Faces
// commands above (and findGroupParentActivityNotAmong(), reused as-is -
// it only ever looks at Activities/WBS nodes, never at which category
// created them), for road/track networks and similar linear runs
// (electrical wiring, pipe runs, ...) instead of flat surfaces:
//
//  - Clustering is clusterPolylinesBySharedVertex() above - the same
//    shared-vertex connected-components rule clusterFacesBySharedVertex()
//    uses, just over Polylines' own nodes[] instead of Faces'.
//  - A polyline's own "area" stand-in is its length (polylineLength()
//    below, plain sum of consecutive segment distances along its own
//    nodes[]), and its auto-derived Activity name reads length plus its
//    start/end points converted to real-world lon/lat (rather than a
//    face's single center point, since a line - unlike a flat
//    patch - has two ends worth distinguishing) - e.g. `Polyline 4:
//    182.30 m (40.71280, -74.00600) → (40.71500, -74.00800)`.
//  - Scheduling uses its OWN separate work-rate constant
//    (scheduleProductionRateMPerDay, m/day, globalVariables.pde) rather
//    than Faces' own m²/day one - an area-rate and a length-rate are
//    different units entirely, so sharing one number between a road
//    network and a roof would silently produce nonsense durations
//    whichever one you forgot to change. It DOES share
//    scheduleDraftScheduleSequential (the Sequential Scheduling toggle)
//    with the Faces command - "one crew, back-to-back, or everything
//    starting together" is a scheduling-mode preference that applies
//    the same way regardless of what geometry is being scheduled, so
//    there's no equivalent reason to split that one in two.
//
// This app has no km/m (or other) unit toggle anywhere - every importer
// (GBXML/IFC) normalizes feet/inches/mm to meters at import time, and
// everything measured elsewhere (Face Area, Camera Clip Near, ...) is
// always in one fixed unit with no runtime switch. scheduleProductionRateMPerDay
// stays in plain meters for the same reason, with a wider Spinner range
// than Faces' own rate (roads/tracks can run to tens of kilometers) -
// typing "2000" for a fast road crew is no harder than "2" would be for
// a hypothetical km/day field, so the big range does the same job a
// unit toggle would without introducing a new concept.

float polylineLength (int polylineIndex) {
  int[] nodes = allPolylines.nodes[polylineIndex];
  float total = 0;
  for (int j = 0; j + 1 < nodes.length; j++) {
    int vA = nodes[j];
    int vB = nodes[j + 1];
    total += dist(
      allPoints.getX(vA), allPoints.getY(vA), allPoints.getZ(vA),
      allPoints.getX(vB), allPoints.getY(vB), allPoints.getZ(vB)
    );
  }
  return total;
}

String autoActivityNameForPolyline (int polylineIndex) {
  int[] nodes = allPolylines.nodes[polylineIndex];
  float length = polylineLength(polylineIndex);

  int firstV = nodes[0];
  int lastV = nodes[nodes.length - 1];
  float[] startLonLatAlt = exportGeojsonPointToLonLatAlt(allPoints.getX(firstV), allPoints.getY(firstV), allPoints.getZ(firstV));
  float[] endLonLatAlt = exportGeojsonPointToLonLatAlt(allPoints.getX(lastV), allPoints.getY(lastV), allPoints.getZ(lastV));

  return "Polyline " + polylineIndex + ": " + activityNameNumberDot(length, 0, 2) + " m" +
         " (" + activityNameNumberDot(startLonLatAlt[1], 0, 5) + ", " + activityNameNumberDot(startLonLatAlt[0], 0, 5) + ")" +
         " → (" + activityNameNumberDot(endLonLatAlt[1], 0, 5) + ", " + activityNameNumberDot(endLonLatAlt[0], 0, 5) + ")";
}

int scheduleAutoLinkAndActivityFromSelectedPolylines () {
  int[] selectedPolylines = Select3D.polylineSelection;
  if (selectedPolylines == null || selectedPolylines.length == 0) {
    printError("Auto Link And Activity From Selected Polylines: select at least one polyline first.");
    return 0;
  }

  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num && UI_rollout.currentScheduleSelectionKind.equals("wbs");
  int wbsForNewTopLevelNodes = hasCurrentWbs ? UI_rollout.currentWbsNodeIndex : -1;

  ArrayList<ArrayList<Integer>> clusters = clusterPolylinesBySharedVertex(selectedPolylines);
  int createdCount = 0;

  for (ArrayList<Integer> cluster : clusters) {
    if (cluster.size() == 1) {
      int p = selectedPolylines[cluster.get(0)];
      int activity = allActivities.create(autoActivityNameForPolyline(p), wbsForNewTopLevelNodes);
      setLinkedActivityForTarget(new ExtraParamsSelectionTarget("polyline", p), activity);
      createdCount++;
      continue;
    }

    int groupWbsNode = allWbsNodes.create("", "Group of " + cluster.size() + " Polylines", wbsForNewTopLevelNodes);
    allActivities.create("Group of " + cluster.size() + " Polylines", groupWbsNode);
    createdCount++;

    for (int pi : cluster) {
      int p = selectedPolylines[pi];
      int childActivity = allActivities.create(autoActivityNameForPolyline(p), groupWbsNode);
      setLinkedActivityForTarget(new ExtraParamsSelectionTarget("polyline", p), childActivity);
      createdCount++;
    }
  }

  UI_rollout.revise();
  return createdCount;
}

// Sets (or rejects) the project-wide Production Rate for polylines
// (globalVariables.pde's own scheduleProductionRateMPerDay) - same
// command-line-sibling reasoning as scheduleSetProductionRate() above,
// just the m/day field instead of the m²/day one.
void scheduleSetProductionRateForPolylines (float mPerDay) {
  if (mPerDay <= 0) {
    printError("SetPolylineProductionRate: rate must be greater than 0.");
    return;
  }
  scheduleProductionRateMPerDay = mPerDay;
  UI_rollout.revise();
}

int scheduleDraftScheduleFromSelectedPolylines () {
  int[] selectedPolylines = Select3D.polylineSelection;
  if (selectedPolylines == null || selectedPolylines.length == 0) {
    printError("Draft Schedule From Selected Polylines: select at least one polyline first.");
    return 0;
  }
  if (scheduleProductionRateMPerDay <= 0) {
    printError("Draft Schedule From Selected Polylines: Production Rate must be greater than 0.");
    return 0;
  }

  float anchorDay = (scheduleAsOfDate != 0) ? scheduleAsOfDate : allActivities.daysFromYMD(year(), month(), day());
  float cursor = anchorDay;
  int scheduledCount = 0;

  ArrayList<ArrayList<Integer>> clusters = clusterPolylinesBySharedVertex(selectedPolylines);

  beginScheduleChange();

  for (ArrayList<Integer> cluster : clusters) {
    ArrayList<Integer> clusterActivities = new ArrayList<Integer>();

    for (int pi : cluster) {
      int p = selectedPolylines[pi];
      int activity = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("polyline", p));
      if (activity < 0 || activity >= allActivities.num || allActivities.isDeleted(activity)) continue; // not linked (or stale) - nothing to schedule

      float length = polylineLength(p);
      int durationDays = ceil(length / scheduleProductionRateMPerDay);

      float start = scheduleDraftScheduleSequential ? cursor : anchorDay;
      float finish = start + durationDays;

      allActivities.setScheduleStart(activity, start);
      allActivities.setScheduleFinish(activity, finish);

      if (scheduleDraftScheduleSequential) cursor = finish;

      clusterActivities.add(activity);
      scheduledCount++;
    }

    if (clusterActivities.size() >= 2) {
      int parent = findGroupParentActivityNotAmong(clusterActivities);
      if (parent >= 0) {
        float minStart = allActivities.scheduleStart[clusterActivities.get(0)];
        float maxFinish = allActivities.scheduleFinish[clusterActivities.get(0)];
        for (int a : clusterActivities) {
          minStart = min(minStart, allActivities.scheduleStart[a]);
          maxFinish = max(maxFinish, allActivities.scheduleFinish[a]);
        }
        allActivities.setScheduleStart(parent, minStart);
        allActivities.setScheduleFinish(parent, maxFinish);
      }
    }
  }

  endScheduleChange();
  UI_rollout.revise();

  if (scheduledCount == 0) {
    // Same "looks like a silent no-op" case as the faces version above -
    // selection and rate were both valid, but every selected polyline
    // fell through the "not linked (or stale)" continue above, most
    // commonly because it was never run through "Auto Link And Activity
    // From Selected Polylines" (or linked any other way) first.
    printError("Draft Schedule From Selected Polylines: none of the selected polylines are linked to an Activity yet - run \"Auto Link And Activity From Selected Polylines\" first.");
  }

  return scheduledCount;
}

// "Select Immediate Successors"/"Select All Successors" - same
// single-Activity source (UI_rollout.currentActivityIndex) and the same
// "select an Activity first" guard scheduleLinkCurrentSelectionToCurrentActivity()
// just above already uses, but the other direction: rather than
// linking whatever's currently selected TO the current Activity, these
// REPLACE the current 3D selection with every entity linked to one of
// the current Activity's own successors -
// immediateSuccessorActivities()/allSuccessorActivities()
// (scheduleLinking.pde) supply which Activities count (any outgoing
// Link counts toward "successor", whatever its own type or lag -
// settled design), selectEntitiesAcrossAllCategoriesLinkedToAnyOf()
// (scheduleSelection.pde) turns that Activity set into the actual
// cross-category 3D selection. "Immediate" is one hop only; "All" is
// the full transitive closure, however many hops deep, cycle-safe.
int scheduleSelectImmediateSuccessors () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("Select Immediate Successors: select an Activity first.");
    return 0;
  }
  return selectEntitiesAcrossAllCategoriesLinkedToAnyOf(immediateSuccessorActivities(n));
}

int scheduleSelectAllSuccessors () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("Select All Successors: select an Activity first.");
    return 0;
  }
  return selectEntitiesAcrossAllCategoriesLinkedToAnyOf(allSuccessorActivities(n));
}

// "Select Immediate Predecessors"/"Select All Predecessors" - the exact
// mirror image of "Select Immediate Successors"/"Select All Successors"
// just above, walking the Links network backward instead of forward
// (immediatePredecessorActivities()/allPredecessorActivities(),
// scheduleLinking.pde) - same guard, same cross-category replace.
int scheduleSelectImmediatePredecessors () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("Select Immediate Predecessors: select an Activity first.");
    return 0;
  }
  return selectEntitiesAcrossAllCategoriesLinkedToAnyOf(immediatePredecessorActivities(n));
}

int scheduleSelectAllPredecessors () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("Select All Predecessors: select an Activity first.");
    return 0;
  }
  return selectEntitiesAcrossAllCategoriesLinkedToAnyOf(allPredecessorActivities(n));
}

// UnlinkObject <category> <index> - the command-line counterpart to the
// Linked Objects list's own inline "x" button (uiRollout.pde), same
// "every list's own x Remove also has a typed command" shape
// RemoveLink/RemoveResourceAssignment above already establish. Category
// validity is checked the same way extraParamsEntityCountForCategory()
// itself already treats an unrecognized category - a count of 0, so any
// index at all is out of range for it - rather than a separate,
// duplicated whitelist of category names here.
void scheduleUnlinkObject (String category, int index) {
  int count = extraParamsEntityCountForCategory(category);
  if (index < 0 || index >= count) {
    printError("UnlinkObject: invalid " + category + " index " + index + ".");
    return;
  }
  setLinkedActivityForTarget(new ExtraParamsSelectionTarget(category, index), -1);
}

// Reconstructs the free-text tail of a command (e.g. SetActivityName's
// own Activity name, which may contain spaces) from args[startIndex..] -
// runScriptDispatch.pde's own matchFirstToken tier passes the full,
// still space-split token array through unchanged (its own comment on
// why this file's own commands are registered as a single token rather
// than a multi-word caption), so every word after the command name
// itself arrives as a separate element that needs rejoining here.
String scheduleJoinArgsFrom (String[] args, int startIndex) {
  StringBuilder sb = new StringBuilder();
  for (int i = startIndex; i < args.length; i++) {
    if (i > startIndex) sb.append(' ');
    sb.append(args[i]);
  }
  return sb.toString();
}

// =============================================================================
// Baseline capture - "Set Baseline 1"/"Set Baseline 2". A deliberate,
// explicit snapshot of every non-deleted Activity's own CURRENT
// scheduleStart/scheduleFinish into one of the two independent baseline
// slots (Activities' own baseline1Start/baseline1Finish/baseline2Start/
// baseline2Finish - activities.pde's own header comment on those fields
// explains why two generic, unnamed slots rather than one: design
// discussion settled on "a person picks which baseline to compare
// against later, defaulting to Baseline 1", not fixed "original"/
// "current re-plan" semantics). Overwrites whatever was previously
// captured in that slot - there's no history of baselines, just "the
// current Baseline 1" and "the current Baseline 2", same single-slot-
// per-thing shape every other Schedule field already has. One undo step
// for the whole sweep, same shape as schedulePurgeDeletedActivities()/
// scheduleShading.pde's own syncAllPhaseRatiosFromActivities().
//
// Deleted (tombstoned) Activities are skipped - a baseline is a
// snapshot of the active plan, not of the tombstone list - and
// purgeDeleted()'s own compaction (activities.pde) already drops a
// baseline entry the moment its Activity is actually purged, the same
// way it already drops scheduleStart/scheduleFinish: baseline1Start/
// baseline1Finish/baseline2Start/baseline2Finish are just two more
// pairs of parallel arrays that method keeps in sync.
//
// Deliberately two near-identical functions rather than one taking a
// slot number - same choice this file already made for the 4 near-
// identical date setters above (scheduleSetActivityPlannedStart and
// siblings), so each stays a plain, no-argument, directly-putAction-able
// command (actions.pde/uiMenuBar.pde), consistent with "New Root WBS"/
// "Purge Deleted Activities" and everything else in the Schedule menu
// that takes no input.
void scheduleSetBaseline1 () {
  beginScheduleChange();
  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;
    allActivities.setBaseline1Start(a, allActivities.getScheduleStart(a));
    allActivities.setBaseline1Finish(a, allActivities.getScheduleFinish(a));
  }
  endScheduleChange();
  UI_rollout.revise();
}

// =============================================================================
// Reschedule - the project's own status-update action. Scope settled
// explicitly in discussion before this was built: completion-only. It
// NEVER moves an Activity's own Planned/Actual dates (no dependency/
// CPM awareness - P6's own "Reschedule" pushes remaining work against
// the network; this one plain does not), and it NEVER touches Status
// either - Status stays whatever it was, set by hand via
// SetActivityStatus. All it does is re-derive and write completion
// (activities.pde's own completionFromAsOfDate()) from the project's
// current scheduleAsOfDate (globalVariables.pde).
//
// Snapshots the CURRENT completion into previousCompletion
// (activities.pde) before overwriting it, every single time this runs -
// "one step back", automatic, not a deliberate picked slot the way Set
// Baseline 1/Set Baseline 2 are. That's the distinction discussion
// settled: a Baseline must never move just because the live schedule
// does; previousCompletion is meant to always be exactly what
// completion held one Reschedule ago, moved every time.
//
// Deleted Activities are skipped, same reason every other Schedule
// sweep in this file already skips them - a reschedule is a status
// update to the active plan, not to the tombstone list.
void scheduleReschedule () {
  beginScheduleChange();
  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;
    float derived = allActivities.completionFromAsOfDate(a, scheduleAsOfDate);
    allActivities.setPreviousCompletion(a, allActivities.getCompletion(a));
    allActivities.setCompletion(a, derived);
  }
  endScheduleChange();
  UI_rollout.revise();
}

// =============================================================================
// 4D shading sync - thin, putAction-able wrappers around
// scheduleShading.pde's own two sweeps (that file's own header comment
// explains the "static completion" vs. "date-driven" split between
// them). Both return the number of entities actually synced - a plain
// int a test or a future caller can assert against, same shape every
// other scheduleXxx() wrapper in this file already returns its own
// underlying sweep/computation's count or result in. Neither is backed
// by a persistent UI_rollout result the way Critical Path/Resource
// Overallocation are (there's nothing to display beyond what already
// happens automatically): running either one's feedback IS the 3D
// viewport's own Phase Ratio shading changing, immediately, exactly as
// if every linked entity's phaseRatio had been set by hand.
int scheduleSyncShadingToActivities () {
  return syncAllPhaseRatiosFromActivities();
}

// Drives the sync from the project's own current scheduleAsOfDate
// (globalVariables.pde) - same "the project's own current As-Of Date,
// no separate argument to pass" shape scheduleReschedule() itself
// already uses for the exact same field - rather than exposing
// syncAllPhaseRatiosFromActivitiesAsOf()'s own arbitrary-date argument
// directly as a command. A future timeline-scrub widget that wants to
// preview a date other than the project's own current As-Of Date can
// still call syncAllPhaseRatiosFromActivitiesAsOf() itself.
int scheduleSyncShadingToAsOfDate () {
  return syncAllPhaseRatiosFromActivitiesAsOf(scheduleAsOfDate);
}

// =============================================================================
// "Select In Progress X" - plain, no-argument, putAction-able commands
// (actions.pde) wrapping scheduleSelection.pde's own
// selectInProgressEntitiesOfCategory(), one per PHASE_RATIO_CATEGORIES
// category (scheduleShading.pde). Same "the project's own current
// As-Of Date, no separate argument to pass" shape scheduleReschedule()/
// scheduleSyncShadingToAsOfDate() immediately above already use for the
// exact same scheduleAsOfDate field - a future timeline-scrub widget
// that wants to preview a different moment can still call
// selectInProgressEntitiesOfCategory() itself with an arbitrary asOfDays.
// Each REPLACES that category's own current selection outright and
// returns how many entities it ended up selecting (0 for "nothing
// linked, or nothing linked turned out in progress") - same "report the
// count" shape every other scheduleXxx() sweep in this file returns.
int scheduleSelectAllInProgressFaces () {
  return selectInProgressEntitiesOfCategory("face", scheduleAsOfDate);
}

int scheduleSelectAllInProgressPolylines () {
  return selectInProgressEntitiesOfCategory("polyline", scheduleAsOfDate);
}

int scheduleSelectAllInProgressSolids () {
  return selectInProgressEntitiesOfCategory("solid", scheduleAsOfDate);
}

int scheduleSelectAllInProgressModel1Ds () {
  return selectInProgressEntitiesOfCategory("model1d", scheduleAsOfDate);
}

int scheduleSelectAllInProgressModel2Ds () {
  return selectInProgressEntitiesOfCategory("model2d", scheduleAsOfDate);
}

// "group" itself, direct links only - see selectInProgressEntitiesOfCategory()'s
// own header comment (scheduleSelection.pde) for why a Group never
// cascades from another Group the way a Face/Polyline/Solid/Model1D/
// Model2D cascades from the Group that owns it.
int scheduleSelectAllInProgressGroups () {
  return selectInProgressEntitiesOfCategory("group", scheduleAsOfDate);
}

// "Select Completed X" - same shape as the "Select In Progress X" block
// just above, one per PHASE_RATIO_CATEGORIES category plus "group"
// itself, wrapping scheduleSelection.pde's own
// selectCompletedEntitiesOfCategory() instead: every entity linked
// (directly, or via a linked Group - see that file's own header
// comment on the cascade) to an Activity that's already FINISHED as of
// the project's own current As-Of Date.
int scheduleSelectAllCompletedFaces () {
  return selectCompletedEntitiesOfCategory("face", scheduleAsOfDate);
}

int scheduleSelectAllCompletedPolylines () {
  return selectCompletedEntitiesOfCategory("polyline", scheduleAsOfDate);
}

int scheduleSelectAllCompletedSolids () {
  return selectCompletedEntitiesOfCategory("solid", scheduleAsOfDate);
}

int scheduleSelectAllCompletedModel1Ds () {
  return selectCompletedEntitiesOfCategory("model1d", scheduleAsOfDate);
}

int scheduleSelectAllCompletedModel2Ds () {
  return selectCompletedEntitiesOfCategory("model2d", scheduleAsOfDate);
}

int scheduleSelectAllCompletedGroups () {
  return selectCompletedEntitiesOfCategory("group", scheduleAsOfDate);
}

// "Select Not Started X" - same shape again, wrapping
// selectNotStartedEntitiesOfCategory(): every entity linked to an
// Activity that has NOT yet started as of the project's own current
// As-Of Date (its own effective Start, Actual if set else Planned,
// still lies in the future).
int scheduleSelectAllNotStartedFaces () {
  return selectNotStartedEntitiesOfCategory("face", scheduleAsOfDate);
}

int scheduleSelectAllNotStartedPolylines () {
  return selectNotStartedEntitiesOfCategory("polyline", scheduleAsOfDate);
}

int scheduleSelectAllNotStartedSolids () {
  return selectNotStartedEntitiesOfCategory("solid", scheduleAsOfDate);
}

int scheduleSelectAllNotStartedModel1Ds () {
  return selectNotStartedEntitiesOfCategory("model1d", scheduleAsOfDate);
}

int scheduleSelectAllNotStartedModel2Ds () {
  return selectNotStartedEntitiesOfCategory("model2d", scheduleAsOfDate);
}

int scheduleSelectAllNotStartedGroups () {
  return selectNotStartedEntitiesOfCategory("group", scheduleAsOfDate);
}

// "Select On Hold X" - same shape again, wrapping
// selectOnHoldEntitiesOfCategory(): every entity linked (directly, or
// via a linked Group) to an Activity currently on hold, or that was on
// hold as of the project's own current As-Of Date (isOnHoldAsOf()'s own
// header comment, activities.pde, on the closed-vs-open-ended
// distinction). Selects nothing on a project where nothing has ever
// been put on hold - isOnHoldAsOf() reads false for every Activity
// whose own suspendDate is still 0.
int scheduleSelectAllOnHoldFaces () {
  return selectOnHoldEntitiesOfCategory("face", scheduleAsOfDate);
}

int scheduleSelectAllOnHoldPolylines () {
  return selectOnHoldEntitiesOfCategory("polyline", scheduleAsOfDate);
}

int scheduleSelectAllOnHoldSolids () {
  return selectOnHoldEntitiesOfCategory("solid", scheduleAsOfDate);
}

int scheduleSelectAllOnHoldModel1Ds () {
  return selectOnHoldEntitiesOfCategory("model1d", scheduleAsOfDate);
}

int scheduleSelectAllOnHoldModel2Ds () {
  return selectOnHoldEntitiesOfCategory("model2d", scheduleAsOfDate);
}

int scheduleSelectAllOnHoldGroups () {
  return selectOnHoldEntitiesOfCategory("group", scheduleAsOfDate);
}

// "Select Delayed X" - same shape again, wrapping
// selectDelayedEntitiesOfCategory(): every entity linked (directly, or
// via a linked Group) to an Activity that is overdue against its own
// current schedule as of the project's own current As-Of Date - not
// actually finished, yet the As-Of Date has already reached its
// Schedule Finish (isDelayedAsOf()'s own header comment, activities.pde,
// on why that's exactly the condition "Select All Completed X" is
// otherwise silently taking on faith). An Activity currently on hold
// never shows up here either, same On-Hold-wins exclusion In Progress/
// Not Started already have.
int scheduleSelectAllDelayedFaces () {
  return selectDelayedEntitiesOfCategory("face", scheduleAsOfDate);
}

int scheduleSelectAllDelayedPolylines () {
  return selectDelayedEntitiesOfCategory("polyline", scheduleAsOfDate);
}

int scheduleSelectAllDelayedSolids () {
  return selectDelayedEntitiesOfCategory("solid", scheduleAsOfDate);
}

int scheduleSelectAllDelayedModel1Ds () {
  return selectDelayedEntitiesOfCategory("model1d", scheduleAsOfDate);
}

int scheduleSelectAllDelayedModel2Ds () {
  return selectDelayedEntitiesOfCategory("model2d", scheduleAsOfDate);
}

int scheduleSelectAllDelayedGroups () {
  return selectDelayedEntitiesOfCategory("group", scheduleAsOfDate);
}

// "Select Critical X" - same shape again, wrapping
// selectCriticalEntitiesOfCategory(): every entity linked (directly, or
// via a linked Group) to an Activity the last "Compute Critical Path"
// run found critical (total float <= 0). Unlike every Select-All-X
// command above, this one takes no asOfDays at all - selectCriticalEntitiesOfCategory()'s
// own header comment (scheduleSelection.pde) on why it reads only the
// cached UI_rollout.criticalPathResult rather than recomputing fresh.
// Selects nothing on a project where Compute Critical Path has never
// been run, or where the last run found a cycle.
int scheduleSelectAllCriticalFaces () {
  return selectCriticalEntitiesOfCategory("face");
}

int scheduleSelectAllCriticalPolylines () {
  return selectCriticalEntitiesOfCategory("polyline");
}

int scheduleSelectAllCriticalSolids () {
  return selectCriticalEntitiesOfCategory("solid");
}

int scheduleSelectAllCriticalModel1Ds () {
  return selectCriticalEntitiesOfCategory("model1d");
}

int scheduleSelectAllCriticalModel2Ds () {
  return selectCriticalEntitiesOfCategory("model2d");
}

int scheduleSelectAllCriticalGroups () {
  return selectCriticalEntitiesOfCategory("group");
}

// "Filter Non-Critical From Selection" - the thin action wrapper around
// filterNonCriticalFromCurrentSelection() (scheduleSelection.pde), same
// shape as scheduleLinkCurrentSelectionToCurrentActivity() just above:
// a plain, no-argument, no-asOfDays menu item that acts on whatever is
// currently selected rather than one named category. Narrows that
// selection down to just the entities critical per the last Compute
// Critical Path run, dropping everything else - returns how many
// remain selected afterward.
int scheduleFilterNonCriticalFromSelection () {
  return filterNonCriticalFromCurrentSelection();
}

void scheduleSetBaseline2 () {
  beginScheduleChange();
  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;
    allActivities.setBaseline2Start(a, allActivities.getScheduleStart(a));
    allActivities.setBaseline2Finish(a, allActivities.getScheduleFinish(a));
  }
  endScheduleChange();
  UI_rollout.revise();
}

// =============================================================================
// Calendars (calendars.pde) - step 1 of "Calendars -> Critical Path ->
// Resource Overallocation" (design discussion before this was built).
// None of these are wrapped in beginScheduleChange()/endScheduleChange() -
// Calendars sits outside the Schedule undo-history's own snapshot
// (calendars.pde's own header comment, same reasoning as
// globalVariables.pde's own scheduleAsOfDate/allDefaultCalendarIndex),
// so wrapping a change here would push a spurious "undo does nothing
// visible" entry. scheduleSetActivityCalendar() at the bottom is the
// one exception - it writes an Activities field, so it follows every
// other per-Activity setter's own beginScheduleChange()/
// endScheduleChange() convention instead.

// Returns the newly-created Calendar's own index - callers that don't
// need it (the "New Calendar" menu/console action, the rollout button)
// simply ignore the return value, same as any other Java call whose
// result isn't needed.
int scheduleCreateCalendar () {
  int n = allCalendars.create("Calendar " + (allCalendars.num + 1));
  // First Calendar in the project - make it the default outright,
  // rather than leaving the person to separately call
  // SetDefaultCalendar right after creating their very first one.
  // Every later Calendar leaves allDefaultCalendarIndex alone - only an
  // explicit SetDefaultCalendar changes it from then on.
  if (allDefaultCalendarIndex < 0) allDefaultCalendarIndex = n;
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
  return n;
}

void scheduleSetDefaultCalendar (int calendarIndex) {
  if (calendarIndex != -1 && (calendarIndex < 0 || calendarIndex >= allCalendars.num)) {
    printError("SetDefaultCalendar: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  allDefaultCalendarIndex = calendarIndex;
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleSetCalendarName (int calendarIndex, String name) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("SetCalendarName: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  allCalendars.setName(calendarIndex, name);
  UI_rollout.invalidateCriticalPathResult(); // a Calendar name change alone doesn't affect its own numbers, invalidated anyway for the same "err toward too often" reasoning endScheduleChange() documents (globalFunctions.pde)
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// dayOfWeek: 0=Sunday..6=Saturday, same indexing as
// Calendars.dayOfWeek() itself (calendars.pde's own header comment).
void scheduleToggleCalendarWorkingDay (int calendarIndex, int dayOfWeek) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("ToggleCalendarWorkingDay: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  if (dayOfWeek < 0 || dayOfWeek > 6) {
    printError("ToggleCalendarWorkingDay: day of week must be 0 (Sunday) through 6 (Saturday), not " + dayOfWeek + ".");
    return;
  }
  allCalendars.toggleWorkingDay(calendarIndex, dayOfWeek);
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// Shared arg-parsing for AddCalendarExceptionDay/RemoveCalendarExceptionDay
// below - both need a real date (unlike scheduleParseDateArgOrClear()'s
// own callers, "clear" has no meaning for a single exception day, so
// this is intentionally a thinner wrapper, not a reuse of that one).
private int scheduleParseCalendarExceptionDateArg (String raw) {
  if (raw == null || raw.trim().length() < 10) return SCHEDULE_DATE_ARG_INVALID;
  try {
    int year = Integer.parseInt(raw.substring(0, 4));
    int month = Integer.parseInt(raw.substring(5, 7));
    int day = Integer.parseInt(raw.substring(8, 10));
    return allActivities.daysFromYMD(year, month, day);
  }
  catch (Exception e) {
    return SCHEDULE_DATE_ARG_INVALID;
  }
}

void scheduleAddCalendarExceptionDay (int calendarIndex, String date) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("AddCalendarExceptionDay: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  int days = scheduleParseCalendarExceptionDateArg(date);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("AddCalendarExceptionDay: invalid date \"" + date + "\" - use yyyy-MM-dd.");
    return;
  }
  allCalendars.addExceptionDay(calendarIndex, days);
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleRemoveCalendarExceptionDay (int calendarIndex, String date) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("RemoveCalendarExceptionDay: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  int days = scheduleParseCalendarExceptionDateArg(date);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("RemoveCalendarExceptionDay: invalid date \"" + date + "\" - use yyyy-MM-dd.");
    return;
  }
  allCalendars.removeExceptionDay(calendarIndex, days);
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// GenerateSpringTideExceptionDays - see Calendars.generateSpringTideExceptionDays()
// (calendars.pde) for why this generates plain exception days rather
// than a CalendarSeason the way GenerateClimateSeason below does.
// startDate/endDate reuse scheduleParseCalendarExceptionDateArg() above
// (same yyyy-MM-dd convention as AddCalendarExceptionDay/
// RemoveCalendarExceptionDay) for the absolute date range to scan.
void scheduleGenerateSpringTideExceptionDays (int calendarIndex, String startDate, String endDate, int daysBefore, int daysAfter) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("GenerateSpringTideExceptionDays: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  int startDays = scheduleParseCalendarExceptionDateArg(startDate);
  if (startDays == SCHEDULE_DATE_ARG_INVALID) {
    printError("GenerateSpringTideExceptionDays: invalid start date \"" + startDate + "\" - use yyyy-MM-dd.");
    return;
  }
  int endDays = scheduleParseCalendarExceptionDateArg(endDate);
  if (endDays == SCHEDULE_DATE_ARG_INVALID) {
    printError("GenerateSpringTideExceptionDays: invalid end date \"" + endDate + "\" - use yyyy-MM-dd.");
    return;
  }
  if (endDays < startDays) {
    printError("GenerateSpringTideExceptionDays: end date \"" + endDate + "\" is before start date \"" + startDate + "\".");
    return;
  }
  if (daysBefore < 0 || daysAfter < 0) {
    printError("GenerateSpringTideExceptionDays: daysBefore/daysAfter must be 0 or more.");
    return;
  }
  int added = allCalendars.generateSpringTideExceptionDays(calendarIndex, startDays, endDays, daysBefore, daysAfter);
  println("GenerateSpringTideExceptionDays: added " + added + " exception day(s).");
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// ================= Calendar Seasons ==========================================
// AddCalendarSeason/GenerateClimateSeason/
// RefineCalendarSeasonWithEnsembleForecast/RemoveCalendarSeason -
// single camelCase tokens, not the multi-word captions they were first
// discussed as, because runScriptDispatch.pde's own matchFullLine/
// matchTrailingWordRemoved tiers only ever supply zero or exactly one
// trailing argument to a multi-word command name; these each need
// several. AddLink above is this same file's own existing precedent
// for a single-token command with several positional args, parsed
// entirely in its own putAction lambda (actions.pde) before calling a
// typed scheduleXxx(...) here - GenerateClimateSeason follows the same
// shape, just with two of its positional "arguments" being free-text
// phrases (a layer name, a stat name) instead of a single token, which
// is what scheduleMatchPhraseAt() below exists to parse.

// "MM-dd" (no year - a season recurs every year, CalendarSeason's own
// header comment) - returns {month, day}, or null on anything that
// doesn't parse to a plausible month/day pair. Deliberately permissive
// about which day values a given month actually has (e.g. "02-30" is
// accepted here) - TIME.convert2Date() is the single place that would
// need to special-case that, and every other date arg in this file
// already leaves that same validation to its own eventual consumer
// rather than duplicating a calendar-days-in-month table here.
int[] scheduleParseMonthDayArg (String raw) {
  if (raw == null) return null;
  String[] parts = raw.split("-");
  if (parts.length != 2) return null;
  try {
    int month = Integer.parseInt(parts[0]);
    int day = Integer.parseInt(parts[1]);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return new int[] { month, day };
  }
  catch (Exception e) {
    return null;
  }
}

// Tries to match one of `candidates` (each a plain-English phrase, one
// or more space-separated words - e.g. LAYER's own .descriptions
// entries, or STAT_N_Title's own entries) at args[startIdx] onward,
// against however many consecutive tokens that candidate's own phrase
// has (tokenizeScriptLine() never protects embedded spaces even when
// quoted, runScriptDispatch.pde's own header comment, which is why
// this exists at all instead of just reading args[startIdx] alone).
// Longer candidates are tried before shorter ones so a multi-word
// phrase is never cut short by a different, shorter candidate that
// happens to share its first word (no such collision exists among
// today's LAYER descriptions/STAT_N_Title, but it costs nothing to not
// depend on that staying true). Case-insensitive, since a command-line
// typo in letter case shouldn't be the difference between a match and
// a cryptic error. Returns the matched candidate's own index into
// `candidates` (-1 on no match) and, via outTokensConsumed[0], how
// many args[] slots it occupied (0 on no match) - the caller's own
// next positional argument starts right after that.
int scheduleMatchPhraseAt (String[] args, int startIdx, String[] candidates, int[] outTokensConsumed) {
  outTokensConsumed[0] = 0;

  Integer[] order = new Integer[candidates.length];
  for (int i = 0; i < order.length; i++) order[i] = i;
  java.util.Arrays.sort(order, (a, b) -> candidates[b].split(" ").length - candidates[a].split(" ").length);

  for (int oi : order) {
    String[] want = candidates[oi].split(" ");
    if (startIdx + want.length > args.length) continue;

    boolean matches = true;
    for (int w = 0; w < want.length; w++) {
      if (!args[startIdx + w].equalsIgnoreCase(want[w])) { matches = false; break; }
    }
    if (matches) {
      outTokensConsumed[0] = want.length;
      return oi;
    }
  }
  return -1;
}

void scheduleAddCalendarSeason (int calendarIndex, int startMonth, int startDay, int endMonth, int endDay, String name) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("AddCalendarSeason: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  allCalendars.addManualSeason(calendarIndex, startMonth, startDay, endMonth, endDay, name);
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleGenerateClimateSeason (int calendarIndex, int layerId, int statId, boolean comparisonBelow, float threshold, String name) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("GenerateClimateSeason: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  allCalendars.generateClimateSeason(calendarIndex, layerId, statId, comparisonBelow, threshold, name);
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleRefineCalendarSeasonWithEnsembleForecast (int calendarIndex, int seasonIndex, boolean twoWay) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("RefineCalendarSeasonWithEnsembleForecast: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  if (seasonIndex < 0 || seasonIndex >= allCalendars.getSeasonCount(calendarIndex)) {
    printError("RefineCalendarSeasonWithEnsembleForecast: invalid season index " + seasonIndex + ".");
    return;
  }
  boolean ok = allCalendars.refineSeasonWithEnsembleForecast(calendarIndex, seasonIndex, twoWay);
  if (!ok) {
    printError("RefineCalendarSeasonWithEnsembleForecast: season " + seasonIndex + " on Calendar " + calendarIndex + " isn't climate-generated (AddCalendarSeason's own manual seasons have no layer/stat rule to re-evaluate against the forecast).");
    return;
  }
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleRemoveCalendarSeason (int calendarIndex, int seasonIndex) {
  if (calendarIndex < 0 || calendarIndex >= allCalendars.num) {
    printError("RemoveCalendarSeason: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  if (!allCalendars.removeSeason(calendarIndex, seasonIndex)) {
    printError("RemoveCalendarSeason: invalid season index " + seasonIndex + ".");
    return;
  }
  UI_rollout.invalidateCriticalPathResult();
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// calendarIndex == -1 clears the currently selected Activity back to
// "use the project default" - same convention wbsNodeIndex's own -1
// already uses for "unassigned".
void scheduleSetActivityCalendar (int calendarIndex) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("SetActivityCalendar: select an Activity first.");
    return;
  }
  if (calendarIndex != -1 && (calendarIndex < 0 || calendarIndex >= allCalendars.num)) {
    printError("SetActivityCalendar: invalid Calendar index " + calendarIndex + ".");
    return;
  }
  beginScheduleChange();
  allActivities.setCalendarIndex(n, calendarIndex);
  endScheduleChange();
  UI_rollout.revise();
}

// =============================================================================
// Critical Path (criticalPath.pde) - step 2 of "Calendars -> Critical
// Path -> Resource Overallocation". Thin action wrapper around
// computeCriticalPath() (criticalPath.pde's own pure algorithm),
// following this file's own split between arg-parsing/orchestration
// here and the actual computation living in its own feature file - same
// split Calendars itself uses (the Calendars class lives in
// calendars.pde, every scheduleXxx() action wrapper around it lives
// here).
//
// Never wrapped in beginScheduleChange()/endScheduleChange() - it
// writes nothing to WbsNodes/Activities/Links at all (computeCriticalPath()'s
// own header comment: non-mutating by design), so there's nothing for
// that history to capture, same reasoning Calendars' own action
// functions above already follow for their own (different) reason.
//
// Returns the number of Activities found critical (float <= 0), or -1
// if a cycle was detected - lets a caller (and this file's own tests)
// tell "ran cleanly, found N critical Activities" apart from "couldn't
// run at all" without having to re-read UI_rollout.criticalPathResult
// itself just to check which happened.
int scheduleComputeCriticalPath () {
  CriticalPathResult result = computeCriticalPath();
  UI_rollout.criticalPathResult = result;
  UI_rollout.revise();

  if (result.hasCycle) return -1;

  int criticalCount = 0;
  for (int a = 0; a < result.num; a++) if (result.critical[a]) criticalCount++;
  return criticalCount;
}

// "Select Likely Spatio-Temporal Clashes" (attemptClashDetection.pde) -
// the thin action wrapper around attemptClashDetection(), same split
// scheduleComputeCriticalPath() just above already establishes between
// the pure computation and this file's own UI_rollout-storing trigger.
// Never wrapped in beginScheduleChange()/beginScene3DChange() - it
// writes to neither history (attemptClashDetection()'s own header
// comment: non-mutating by design).
//
// Unlike Critical Path/Resource Overallocation, this one also makes
// its own name literally true: it replaces the current 3D selection
// with every Polyline that took part in ANY hit (deduplicated - a
// Polyline clashing with three different others still gets selected
// once), via UI_rollout.selectSceneExplorerTargets() - the exact same
// "replace the whole current selection with this entity set" helper a
// Scene Explorer row click already uses (uiRollout.pde's own comment
// on that method explains the v1-scoped "replace, no Shift/Ctrl-to-add"
// choice, which applies here too). A zero-hit run still replaces the
// selection - with nothing - the same way clicking an empty Scene
// Explorer row filter would, rather than leaving a stale prior
// selection on screen looking like it's still the answer. Selecting
// the ACTIVITIES each clashing Polyline is linked to is not possible
// the same way - "activity" is not one of EXTRAPARAMS_CATEGORIES (that
// array is scene geometry only), since Activities live in the Schedule
// tab's own WBS tree, a separate selection model entirely.
//
// Returns the number of clashes found.
int scheduleSelectLikelySpatioTemporalClashes () {
  ClashDetectionResult result = attemptClashDetection();
  UI_rollout.clashDetectionResult = result;

  java.util.LinkedHashSet<Integer> clashingPolylines = new java.util.LinkedHashSet<Integer>();
  for (ClashDetectionHit h : result.hits) {
    clashingPolylines.add(h.polylineA);
    clashingPolylines.add(h.polylineB);
  }
  ArrayList<ExtraParamsSelectionTarget> targets = new ArrayList<ExtraParamsSelectionTarget>();
  for (int p : clashingPolylines) targets.add(new ExtraParamsSelectionTarget("polyline", p));
  UI_rollout.selectSceneExplorerTargets(targets);

  UI_rollout.revise();
  return result.hits.size();
}

// =============================================================================
// Resources / ResourceAssignments (resources.pde) - step 3 of
// "Calendars -> Critical Path -> Resource Overallocation".
//
// Resources itself (create/rename/set max availability) follows
// Calendars' own action-function convention exactly, including NOT
// wrapping these in beginScheduleChange()/endScheduleChange() -
// Resources sits outside the Schedule undo-history snapshot, same
// reasoning (resources.pde's own header comment). Each one invalidates
// both cached one-shot results (Critical Path never actually depends on
// Resources, but see endScheduleChange()'s own comment, globalFunctions.pde,
// on why this file already errs toward invalidating Critical Path too
// liberally elsewhere - Resources' own actions below keep that same
// margin rather than trying to prove Critical Path truly can't change).

int scheduleCreateResource () {
  int r = allResources.create("Resource " + (allResources.num + 1));
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
  return r;
}

void scheduleSetResourceName (int resourceIndex, String name) {
  if (resourceIndex < 0 || resourceIndex >= allResources.num) {
    printError("SetResourceName: invalid Resource index " + resourceIndex + ".");
    return;
  }
  allResources.setName(resourceIndex, name);
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

void scheduleSetResourceMaxAvailability (int resourceIndex, float maxAvailability) {
  if (resourceIndex < 0 || resourceIndex >= allResources.num) {
    printError("SetResourceMaxAvailability: invalid Resource index " + resourceIndex + ".");
    return;
  }
  allResources.setMaxAvailability(resourceIndex, maxAvailability);
  UI_rollout.invalidateResourceOverallocationResult();
  UI_rollout.revise();
}

// ResourceAssignments DOES live inside the Schedule undo-history
// snapshot (resources.pde's own header comment), so every one of these
// three wraps its own write in beginScheduleChange()/endScheduleChange() -
// same split scheduleSetActivityCalendar() above already follows for
// the same reason, and endScheduleChange() itself (globalFunctions.pde)
// is what actually invalidates both cached results here, same as every
// other Schedule-history-wrapped write in this file.

// Assigns the currently selected Activity (UI_rollout.currentActivityIndex)
// to consume units of resourceIndex - same "acts on whatever's
// currently selected" convention scheduleAddLinkFromCurrentActivity()
// above already uses. Returns the new assignment's own index, or -1 on
// a validation failure.
int scheduleAssignResourceToCurrentActivity (int resourceIndex, float units) {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    printError("AssignResourceToCurrentActivity: select an Activity first.");
    return -1;
  }
  if (resourceIndex < 0 || resourceIndex >= allResources.num) {
    printError("AssignResourceToCurrentActivity: invalid Resource index " + resourceIndex + ".");
    return -1;
  }
  beginScheduleChange();
  int a = allResourceAssignments.create(n, resourceIndex, units);
  endScheduleChange();
  UI_rollout.revise();
  return a;
}

void scheduleRemoveResourceAssignment (int assignmentIndex) {
  if (assignmentIndex < 0 || assignmentIndex >= allResourceAssignments.num) {
    printError("RemoveResourceAssignment: invalid assignment index " + assignmentIndex + ".");
    return;
  }
  beginScheduleChange();
  allResourceAssignments.removeAt(assignmentIndex);
  endScheduleChange();
  UI_rollout.revise();
}

void scheduleSetResourceAssignmentUnits (int assignmentIndex, float units) {
  if (assignmentIndex < 0 || assignmentIndex >= allResourceAssignments.num) {
    printError("SetResourceAssignmentUnits: invalid assignment index " + assignmentIndex + ".");
    return;
  }
  beginScheduleChange();
  allResourceAssignments.setUnits(assignmentIndex, units);
  endScheduleChange();
  UI_rollout.revise();
}

// Thin action wrapper around computeResourceOverallocation()
// (resources.pde's own pure algorithm) - same split
// scheduleComputeCriticalPath() just above already follows. Never
// wrapped in beginScheduleChange()/endScheduleChange() for the same
// reason that one isn't: non-mutating by design (computeResourceOverallocation()'s
// own header comment).
//
// Returns the number of Resources found overallocated (at least one
// day over their own max availability) - same "count, not the whole
// result object" return convention scheduleComputeCriticalPath() above
// already uses for its own tests/callers.
int scheduleCheckResourceOverallocation () {
  ResourceOverallocationResult result = computeResourceOverallocation();
  UI_rollout.resourceOverallocationResult = result;
  UI_rollout.revise();

  int overallocatedCount = 0;
  for (int r = 0; r < result.numResources; r++) if (result.overallocated[r]) overallocatedCount++;
  return overallocatedCount;
}

// Sets (or clears) the project-wide As-Of Date (globalVariables.pde's
// own scheduleAsOfDate) - the same field the Activities tab's own
// Year/Month/Day Spinner trio edits (uiRollout.pde, drawScheduleTab()),
// just reachable from the command line/a script too, same reason every
// other per-Activity date field already has a SetActivity*Start/Finish
// sibling above. Added for image-regression tests (command/test/*.svs)
// that need to drive the As-Of Date line on the Gantt chart, or "Sync
// Shading to As-Of Date" above, without a mouse. Deliberately NOT
// wrapped in beginScheduleChange()/endScheduleChange() - same reasoning
// scheduleAsOfDate's own declaration comment and the rollout panel's own
// setter give: it sits outside the Schedule undo history's own snapshot
// (undoRedoSchedule.pde's buildScheduleSnapshot() never captures it), so
// wrapping a change here would push a spurious "undo does nothing
// visible" entry.
void scheduleSetAsOfDate (String dateOrClear) {
  int days = scheduleParseDateArgOrClear(dateOrClear);
  if (days == SCHEDULE_DATE_ARG_INVALID) {
    printError("SetAsOfDate: invalid date \"" + dateOrClear + "\" - use yyyy-MM-dd, or \"clear\".");
    return;
  }
  scheduleAsOfDate = days; // scheduleParseDateArgOrClear's own "clear"/"none" already returns 0
  UI_rollout.revise();
}

// Switches the rollout side panel to the Schedule parent tab and one of
// its own children, the same way clicking that child tab's own header
// button (uiRollout.pde's draw(), the "this.child = i" branch) would.
// Added so an image-regression test (command/test/*.svs) can get the
// Gantt tab - or any other Schedule child - actually on screen before
// its own REC.png fires, without driving the mouse: RecordFrame()
// (saveImage.pde) captures the whole window, rollout panel included
// (draw_UI_layers() runs before the screenshot check in
// solarchvision_bim.pde's draw loop), so a screenshot of a specific
// rollout tab is only meaningful if that tab is the one actually
// selected at that moment. Mirrors "^<Parent>" (actions.pde,
// UI_menuBar.openParentMenu()) for the TOP MENU BAR's own dropdown -
// this is the same idea for the SIDE ROLLOUT PANEL instead, which has
// no command-line entry point of its own prior to this.
//
// childIndex is one of UI_rollout's own CHILD_SCHEDULE_* constants.
// Also updates selectedChildForParent[PARENT_SCHEDULE], matching what
// a real click does (uiRollout.pde's draw()), so leaving the Schedule
// tab and coming back later restores this same child rather than
// silently reverting to whichever child was last picked by mouse.
void scheduleShowTab (int childIndex) {
  if (childIndex < UI_rollout.FIRST_CHILD || childIndex >= UI_rollout.allRollouts.get(UI_rollout.PARENT_SCHEDULE).size()) {
    printError("ShowScheduleTab: invalid Schedule child tab index " + childIndex + ".");
    return;
  }
  UI_rollout.parent = UI_rollout.PARENT_SCHEDULE;
  UI_rollout.child = childIndex;
  UI_rollout.selectedChildForParent[UI_rollout.PARENT_SCHEDULE] = childIndex;
  UI_rollout.revise();
}

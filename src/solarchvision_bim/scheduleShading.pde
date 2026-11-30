// Drives the app's existing Phase Ratio shading (faces.pde/polylines.pde/
// model1Ds.pde/model2Ds.pde/solids.pde's own phaseRatio field,
// SHADE.Face_PhaseRatio and friends) from a linked Activity, instead of
// a person hand-setting phaseRatio per entity or via
// autoPhaseRatioFaces_Selection()'s Z-based guess. Deliberately no new
// rendering/color-scale code at all, since Phase Ratio shading already
// exists, already has a UI (Properties panel/command bar - uiRollout.pde),
// and already round-trips through project XML - only its *source of
// truth*, for a linked entity, becomes the Activity it's linked to
// (scheduleLinking.pde) rather than a value set by hand. An unlinked
// entity's own phaseRatio is left exactly as it is; nothing here ever
// touches one with no "activityId".
//
// Two sources of truth, both below: the plain, static one
// (syncPhaseRatioFromLinkedActivity()/syncAllPhaseRatiosFromActivities(),
// reading each linked Activity's own stored, hand-or-Reschedule-set
// Activities.completion), and the date-driven one
// (syncPhaseRatioFromLinkedActivityAsOf()/syncAllPhaseRatiosFromActivitiesAsOf(),
// reading Activities.completionFromAsOfDate() against a given date
// instead) - the actual "driven by a simulated date" half of "4D
// playback", built once this file's own original comment here flagged
// it as a separate, later step. Both are view-only: neither ever writes
// back to Activities.completion itself: that stays scheduleReschedule()'s
// (scheduleMenuActions.pde) own, deliberate, explicit job.
//
// Only the 5 categories that actually carry a phaseRatio field
// (PHASE_RATIO_CATEGORIES, below - the same 5 as
// MODIFY_SELECTED_GROUPABLE_CATEGORIES/extraParamsSelection.pde's own
// list) can be synced directly this way. A "group" link is valid
// (scheduleLinking.pde places no restriction on which category can
// carry a link) and a group itself still has no phaseRatio of its own
// to drive directly - syncPhaseRatioFromLinkedActivity()/
// syncPhaseRatioFromLinkedActivityAsOf() below both still return false
// for one, unchanged. What a Group link now does instead is CASCADE:
// the two whole-scene sweeps (syncAllPhaseRatiosFromActivities()/
// syncAllPhaseRatiosFromActivitiesAsOf(), both below) also walk every
// Group's own member ranges (groups.pde's own Faces/Polylines/Solids/
// Model1Ds/Model2Ds [start,stop] arrays - the same per-category range
// groups.pde's own ungroupedIndicesForCategory() already walks) and
// apply that Group's own linked Activity's value to every member found
// there that ISN'T already synced by a more specific, direct per-entity
// link of its own - see syncPhaseRatioSweep()'s own "touched" comment
// below for exactly how that precedence is kept.
String[] PHASE_RATIO_CATEGORIES = { "face", "polyline", "model1d", "model2d", "solid" };

boolean categoryHasPhaseRatio (String category) {
  for (String c : PHASE_RATIO_CATEGORIES) if (c.equals(category)) return true;
  return false;
}

float getPhaseRatioForTarget (ExtraParamsSelectionTarget target) {
  if (target.category.equals("face")) return allFaces.getPhaseRatio(target.index);
  if (target.category.equals("polyline")) return allPolylines.getPhaseRatio(target.index);
  if (target.category.equals("model1d")) return allModel1Ds.getPhaseRatio(target.index);
  if (target.category.equals("model2d")) return allModel2Ds.getPhaseRatio(target.index);
  if (target.category.equals("solid")) return allSolids.getPhaseRatio(target.index);
  return 1; // same default every category's own getPhaseRatio() already uses
}

// Caller's own job to wrap in beginScene3DChange()/endScene3DChange()
// (same division of responsibility as setExtraParamsObjectForSelection()
// above) - the sync functions below do that once for a whole batch
// rather than once per entity.
void setPhaseRatioForTarget (ExtraParamsSelectionTarget target, float p) {
  if (target.category.equals("face")) { allFaces.ensurePhaseRatioLength(); allFaces.setPhaseRatio(target.index, p); return; }
  if (target.category.equals("polyline")) { allPolylines.ensurePhaseRatioLength(); allPolylines.setPhaseRatio(target.index, p); return; }
  if (target.category.equals("model1d")) { allModel1Ds.ensurePhaseRatioLength(); allModel1Ds.setPhaseRatio(target.index, p); return; }
  if (target.category.equals("model2d")) { allModel2Ds.ensurePhaseRatioLength(); allModel2Ds.setPhaseRatio(target.index, p); return; }
  if (target.category.equals("solid")) { allSolids.ensurePhaseRatioLength(); allSolids.setPhaseRatio(target.index, p); return; }
}

// Pushes target's own linked Activity's completion into its phaseRatio,
// if both (a) target is one of PHASE_RATIO_CATEGORIES and (b) its link
// actually resolves (linkedActivityIndexForTarget() - scheduleLinking.pde,
// already -1-safe for "unlinked" and for a dangling post-purge link).
// Returns true when it actually wrote a value, so a caller sweeping many
// targets (syncAllPhaseRatiosFromActivities(), below) can count how many
// it touched without a second pass. Does not itself open/close a
// Scene3D change boundary - see setPhaseRatioForTarget()'s own comment.
boolean syncPhaseRatioFromLinkedActivity (ExtraParamsSelectionTarget target) {
  if (!categoryHasPhaseRatio(target.category)) return false;
  int activityIndex = linkedActivityIndexForTarget(target);
  if (activityIndex < 0) return false;
  setPhaseRatioForTarget(target, allActivities.getCompletion(activityIndex));
  return true;
}

// [start,stop] inclusive member range of a Group for one of
// PHASE_RATIO_CATEGORIES' own 5 categories - a plain re-dispatch of
// groups.pde's own per-category getStart_X()/getStop_X() pairs, same
// dispatch idiom ungroupedIndicesForCategory() (groups.pde) already
// uses internally. Never called for "group"/"camera"/"section"
// themselves - this file's own syncGroupCascadeFor() below only ever
// asks for one of the 5 phaseRatio-bearing categories.
int[] groupMemberRange (int groupIndex, String category) {
  if (category.equals("face")) return new int[]{ allGroups.getStart_Face(groupIndex), allGroups.getStop_Face(groupIndex) };
  if (category.equals("polyline")) return new int[]{ allGroups.getStart_Polyline(groupIndex), allGroups.getStop_Polyline(groupIndex) };
  if (category.equals("solid")) return new int[]{ allGroups.getStart_Solid(groupIndex), allGroups.getStop_Solid(groupIndex) };
  if (category.equals("model1d")) return new int[]{ allGroups.getStart_Model1D(groupIndex), allGroups.getStop_Model1D(groupIndex) };
  return new int[]{ allGroups.getStart_Model2D(groupIndex), allGroups.getStop_Model2D(groupIndex) }; // "model2d" - the only category left in PHASE_RATIO_CATEGORIES
}

// A linked Activity's own value to cascade, as either the plain stored
// Activities.completion or the date-derived completionFromAsOfDate() -
// the one piece that actually differs between the static and as-of-date
// sweeps below, so both can share the one sweep/cascade implementation
// (syncPhaseRatioSweep()) rather than two near-duplicate copies of the
// same per-category/per-group walk.
interface LinkedActivityValue {
  float forActivity (int activityIndex);
}

// Every Group that resolves a link (linkedActivityIndexForTarget(),
// scheduleLinking.pde), cascaded down into its own member ranges per
// PHASE_RATIO_CATEGORIES category. touched[category][index] is both the
// "already synced by this whole sweep" record the caller (below) built
// from its own direct per-entity pass, and this function's own write-
// through record of what the cascade itself just set - an index with
// touched[...][i] already true (a member with its own, more specific,
// direct activityId link) is left alone entirely, "most specific link
// wins" same as any override system; so is a member a second,
// later-indexed Group's own cascade would otherwise also claim - Groups
// are swept in index order, so the first (lowest-index) Group linked to
// a member wins, the same deterministic "index order decides" shape
// every other sweep in this codebase already has, rather than an
// unspecified/arbitrary last-write-wins. Returns how many member
// entities this cascade pass itself actually set (not counting ones
// left alone because they were already touched).
int syncGroupCascade (java.util.HashMap<String, boolean[]> touched, LinkedActivityValue valueFn) {
  int syncedCount = 0;
  for (int g = 0; g < allGroups.num; g++) {
    int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("group", g));
    if (activityIndex < 0) continue;
    float value = valueFn.forActivity(activityIndex);

    for (String category : PHASE_RATIO_CATEGORIES) {
      int[] range = groupMemberRange(g, category);
      boolean[] touchedForCategory = touched.get(category);
      int lo = max(0, range[0]);
      int hi = min(range[1], touchedForCategory.length - 1);
      for (int i = lo; i <= hi; i++) {
        if (touchedForCategory[i]) continue; // a more specific direct link, or an earlier Group's own cascade, already set this one
        setPhaseRatioForTarget(new ExtraParamsSelectionTarget(category, i), value);
        touchedForCategory[i] = true;
        syncedCount++;
      }
    }
  }
  return syncedCount;
}

// Shared by both syncAllPhaseRatiosFromActivities() and
// syncAllPhaseRatiosFromActivitiesAsOf() below: a direct per-entity pass
// over every phaseRatio-bearing category (same as before Group-cascade
// existed), recording exactly which indices it actually touched per
// category, followed by syncGroupCascade() filling in whatever's left
// from any linked Group. One shared begin/end pair around the whole
// sweep, same reasoning as autoPhaseRatioFaces_Selection()'s own single
// begin/end around its own per-face loop (modify3D.pde) - so Ctrl+Z
// undoes the entire sync (direct links AND every Group's own cascade)
// as one step, not one per entity.
int syncPhaseRatioSweep (LinkedActivityValue valueFn) {
  int syncedCount = 0;
  beginScene3DChange();

  java.util.HashMap<String, boolean[]> touched = new java.util.HashMap<String, boolean[]>();
  for (String category : PHASE_RATIO_CATEGORIES) {
    int count = extraParamsEntityCountForCategory(category);
    boolean[] touchedForCategory = new boolean[count];
    touched.put(category, touchedForCategory);

    for (int i = 0; i < count; i++) {
      int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget(category, i));
      if (activityIndex < 0) continue;
      setPhaseRatioForTarget(new ExtraParamsSelectionTarget(category, i), valueFn.forActivity(activityIndex));
      touchedForCategory[i] = true;
      syncedCount++;
    }
  }

  syncedCount += syncGroupCascade(touched, valueFn);

  endScene3DChange();
  UI_rollout.revise();
  return syncedCount;
}

// Sweeps every entity of every phaseRatio-bearing category, syncing
// whichever ones are actually linked (directly or via a linked Group's
// own cascade - syncPhaseRatioSweep()/syncGroupCascade() above) - the
// "apply the schedule's own current, stored completion to the whole
// scene's shading" entry point scheduleMenuActions.pde's own
// scheduleSyncShadingToActivities() calls.
int syncAllPhaseRatiosFromActivities () {
  return syncPhaseRatioSweep((activityIndex) -> allActivities.getCompletion(activityIndex));
}

// The "driven by a simulated date" half of the "4D playback" comment
// just above, now built: the same sync as syncPhaseRatioFromLinkedActivity()
// above, except the value written is Activities.completionFromAsOfDate()
// (activities.pde) evaluated at asOfDays against the linked Activity's
// own scheduleStart/scheduleFinish/actualStart/actualFinish, not that
// Activity's stored, hand-or-reschedule-set completion. Deliberately
// never writes back to Activities.completion itself - scrubbing a
// playback date is a view-only operation; scheduleReschedule() (Set
// Baseline's own sibling action, scheduleMenuActions.pde) remains the
// one deliberate, explicit action that actually commits a derived
// completion back onto an Activity. A dangling/unlinked target (-1 from
// linkedActivityIndexForTarget()) is "nothing to sync", same as the
// static variant.
boolean syncPhaseRatioFromLinkedActivityAsOf (ExtraParamsSelectionTarget target, float asOfDays) {
  if (!categoryHasPhaseRatio(target.category)) return false;
  int activityIndex = linkedActivityIndexForTarget(target);
  if (activityIndex < 0) return false;
  setPhaseRatioForTarget(target, allActivities.completionFromAsOfDate(activityIndex, asOfDays));
  return true;
}

// The as-of-date sweep - same shape and same single begin/end pair as
// syncAllPhaseRatiosFromActivities() above (so Ctrl+Z undoes a whole
// playback-date scrub as one step), just driven by asOfDays instead of
// each Activity's own stored completion. scheduleMenuActions.pde's own
// scheduleSyncShadingToAsOfDate() is the one caller that matters today -
// a plain, no-argument, putAction-able command (same "the project's own
// current scheduleAsOfDate, no separate argument to pass" shape
// scheduleReschedule() itself already uses) - but this takes asOfDays as
// a plain argument, not scheduleAsOfDate directly, so a future timeline-
// scrub widget can drive it with an arbitrary date of its own without
// that widget having to first write the project's own As-Of Date just to
// preview a different moment.
int syncAllPhaseRatiosFromActivitiesAsOf (float asOfDays) {
  return syncPhaseRatioSweep((activityIndex) -> allActivities.completionFromAsOfDate(activityIndex, asOfDays));
}

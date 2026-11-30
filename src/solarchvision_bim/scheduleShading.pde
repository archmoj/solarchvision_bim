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
// list) can be synced this way. A "group" link is valid (scheduleLinking.pde
// places no restriction on which category can carry a link) but a
// group itself has no phaseRatio of its own to drive - deliberately
// out of scope here; cascading a Group-level link down to its own
// member faces/polylines/solids/model1Ds/model2Ds (groups.pde's own
// Faces/Polylines/Solids/Model1Ds/Model2Ds range arrays) is future
// work, not yet needed by anything this step builds.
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

// Sweeps every entity of every phaseRatio-bearing category, syncing
// whichever ones are actually linked - the "apply the schedule's
// current state to the whole scene's shading" entry point a future
// menu action or 4D-playback timeline scrub would call after moving
// the as-of date forward/back (nothing here reads a date yet -
// Activities.completion is a plain, hand-or-import-set 0..1 value,
// independent of scheduleStart/scheduleFinish, so "4D" here still
// means "driven by completion", not yet "driven by a simulated date";
// deriving completion from an as-of date against each Activity's own
// start/finish is a separate, later step). One shared begin/end pair
// around the whole sweep, same reasoning as autoPhaseRatioFaces_Selection()'s
// own single begin/end around its own per-face loop (modify3D.pde) -
// so Ctrl+Z undoes the entire sync as one step, not one per entity.
int syncAllPhaseRatiosFromActivities () {
  int syncedCount = 0;
  beginScene3DChange();
  for (String category : PHASE_RATIO_CATEGORIES) {
    int count = extraParamsEntityCountForCategory(category);
    for (int i = 0; i < count; i++) {
      if (syncPhaseRatioFromLinkedActivity(new ExtraParamsSelectionTarget(category, i))) {
        syncedCount++;
      }
    }
  }
  endScene3DChange();
  UI_rollout.revise();
  return syncedCount;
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
  int syncedCount = 0;
  beginScene3DChange();
  for (String category : PHASE_RATIO_CATEGORIES) {
    int count = extraParamsEntityCountForCategory(category);
    for (int i = 0; i < count; i++) {
      if (syncPhaseRatioFromLinkedActivityAsOf(new ExtraParamsSelectionTarget(category, i), asOfDays)) {
        syncedCount++;
      }
    }
  }
  endScene3DChange();
  UI_rollout.revise();
  return syncedCount;
}

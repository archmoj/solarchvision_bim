// Drives the app's existing Phase Ratio shading (faces.pde/polylines.pde/
// model1Ds.pde/model2Ds.pde/solids.pde's own phaseRatio field,
// SHADE.Face_PhaseRatio and friends) from a linked Activity's own
// Activities.completion, instead of a person hand-setting phaseRatio
// per entity or via autoPhaseRatioFaces_Selection()'s Z-based guess.
// This is deliberately the whole "4D playback" visualization slice for
// now: no new rendering/color-scale code at all, since Phase Ratio
// shading already exists, already has a UI (Properties panel/command
// bar - uiRollout.pde), and already round-trips through project XML -
// only its *source of truth*, for a linked entity, becomes the
// Activity it's linked to (scheduleLinking.pde) rather than a value
// set by hand. An unlinked entity's own phaseRatio is left exactly as
// it is; nothing here ever touches one with no "activityId".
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

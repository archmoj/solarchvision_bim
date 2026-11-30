// Links an ordinary scene entity (any of EXTRAPARAMS_CATEGORIES'
// 8 categories - face, polyline, model1d, model2d, solid, group,
// camera, section; see extraParamsSelection.pde) to an Activity
// (activities.pde), per the architecture settled in discussion: this
// is exactly the cross-history reference case, Scene3D's own undo
// history on one side and Schedule's own, independent history
// (undoRedoSchedule.pde) on the other, so the link is stored as the
// Activity's stable persistentId (never its array index, which only
// the Schedule history's own undo/redo is allowed to move) inside the
// entity's own extraParams JSON - the exact same generic, already-
// undo-wrapped, already-console-loggable mechanism PARENT_EXTRA_PARAMS
// (uiRollout.pde)/EXTRAPARAMS.SET (extraCommands.pde) already expose
// for every one of those 8 categories today. No new UI is needed for
// a first cut: an entity can already be linked by hand through the
// Extra Params panel's Bulk Edit/Assign Missing tabs, typing the
// Activity's own persistentId (Activities Panel, once built, would
// show it) as the "activityId" value. What's new here is purely the
// resolve/assign/query API other code (a future Activities Panel, 4D
// playback shading, clash detection, ...) builds on, plus a
// dedicated, friendlier assign/unassign pair that goes through the
// very same begin/end-wrapped write path EXTRAPARAMS.SET itself uses,
// so a link made through a future picker UI undoes exactly like one
// made by typing the raw key/value pair today.
final static String ACTIVITY_LINK_KEY = "activityId";

// -1 when target carries no link, or when its "activityId" doesn't
// resolve to any live (non-deleted) Activity - a dangling link left
// behind by a purge is treated as "unassigned", not an error; see
// activities.pde's own findByPersistentId() for why a miss is a plain
// -1 rather than an exception.
int linkedActivityIndexForTarget (ExtraParamsSelectionTarget target) {
  JSONObject obj = getExtraParamsObjectForSelection(target);
  String id = obj.getString(ACTIVITY_LINK_KEY, "");
  if (id.length() == 0) return -1;
  int found = allActivities.findByPersistentId(id);
  if (found < 0) return -1;
  if (allActivities.isDeleted(found)) return -1; // tombstoned, not yet purged - treat the same as "not found"
  return found;
}

// activityIndex < 0 unassigns (removes the key entirely, same
// canonical "nothing here" state every other extraParams key already
// uses - extraParamsHelpers.pde's own extraParamsFromJSONObject()).
// Wrapped in beginScene3DChange()/endScene3DChange() exactly like
// __EXTRAPARAMS_SET__ itself (extraCommands.pde) - the entity's own
// extraParams lives in the Scene3D undo history, never the Schedule
// one, since the link is an attribute of the scene entity, not of the
// Activity.
void setLinkedActivityForTarget (ExtraParamsSelectionTarget target, int activityIndex) {
  JSONObject obj = getExtraParamsObjectForSelection(target);
  if (activityIndex < 0) {
    obj.remove(ACTIVITY_LINK_KEY);
  } else {
    obj.setString(ACTIVITY_LINK_KEY, allActivities.getPersistentId(activityIndex));
  }
  beginScene3DChange();
  setExtraParamsObjectForSelection(target, obj);
  endScene3DChange();
  UI_rollout.revise();
}

// Every scene entity, across all 8 categories, currently linked to
// activityIndex - the query a future 4D-playback shading pass or
// clash-detection sweep needs ("which objects does this Activity
// drive"), the mirror image of linkedActivityIndexForTarget()'s own
// "which Activity does this object point at". Deliberately a plain
// linear scan over every entity of every category rather than a
// maintained reverse index: links are edited rarely (by hand, or via
// a future picker UI) compared to how often geometry itself changes,
// so keeping a separate reverse map in sync would be the costlier,
// more error-prone side of that tradeoff for no real gain yet - see
// extraParamsSelection.pde's own extraParamsEntityCountForCategory()/
// getExtraParamsObjectForSelection() for the same per-category
// dispatch idiom this reuses.
ArrayList<ExtraParamsSelectionTarget> targetsLinkedToActivity (int activityIndex) {
  ArrayList<ExtraParamsSelectionTarget> found = new ArrayList<ExtraParamsSelectionTarget>();
  if (activityIndex < 0) return found;
  String id = allActivities.getPersistentId(activityIndex);

  for (String category : EXTRAPARAMS_CATEGORIES) {
    int count = extraParamsEntityCountForCategory(category);
    for (int i = 0; i < count; i++) {
      ExtraParamsSelectionTarget target = new ExtraParamsSelectionTarget(category, i);
      JSONObject obj = getExtraParamsObjectForSelection(target);
      if (id.equals(obj.getString(ACTIVITY_LINK_KEY, ""))) {
        found.add(target);
      }
    }
  }
  return found;
}

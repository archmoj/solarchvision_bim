// "Select every entity whose linked Activity is ongoing" - the
// selection counterpart to scheduleShading.pde's own Phase Ratio sync,
// deliberately reusing that file's exact same two building blocks:
// PHASE_RATIO_CATEGORIES (the 5 categories that can drive something
// from a linked Activity at all - "group" itself cascades but is never
// a target) and groupMemberRange() (a Group's own [start,stop] member
// range for one of those 5 categories). "Ongoing" itself is
// Activities.isOngoingAsOf() (activities.pde) - started but not yet
// finished, as of a given as-of-days value - not re-defined here.
//
// Same "most specific link wins" precedence as scheduleShading.pde's
// own syncGroupCascade() (see that function's own header comment for
// the full reasoning): an entity with its own direct "activityId" link
// is judged by THAT link's own ongoing-or-not verdict alone, full stop
// - a linking Group's own verdict never overrides it, whatever that
// Group's verdict happens to be. Only an entity with no direct link of
// its own inherits one from whichever Group links it, in Group index
// order (first linked Group wins, same deterministic "index order
// decides" shape as the Phase Ratio cascade).
//
// Each "select ongoing X" command (scheduleSelectAllOngoingFaces() and
// its four siblings, scheduleMenuActions.pde) REPLACES that category's
// whole current selection outright - same "a command decides the
// selection outright" shape Select3D.selectAll()/selectAllOfCategory()
// (mouseClicked.pde) already have, not an add-to/toggle operation.

// Walks every Group that resolves a link (linkedActivityIndexForTarget(),
// scheduleLinking.pde), cascading its own ongoing-or-not verdict into
// category's own member range (groupMemberRange(), scheduleShading.pde)
// - but only into a slot touched[i] doesn't already mark as decided (a
// more specific direct link, or an earlier, lower-index Group's own
// cascade). Mutates touched/shouldSelect in place, same "write-through
// record of what this cascade pass itself just set" shape
// scheduleShading.pde's own syncGroupCascade() already uses, just for
// one category at a time (every "select ongoing X" command only ever
// needs its own single category, unlike the Phase Ratio sweep, which
// touches all 5 in the same single Ctrl+Z step).
void ongoingGroupCascadeForCategory (String category, boolean[] touched, boolean[] shouldSelect, float asOfDays) {
  for (int g = 0; g < allGroups.num; g++) {
    int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("group", g));
    if (activityIndex < 0) continue;
    boolean ongoing = allActivities.isOngoingAsOf(activityIndex, asOfDays);

    int[] range = groupMemberRange(g, category);
    int lo = max(0, range[0]);
    int hi = min(range[1], touched.length - 1);
    for (int i = lo; i <= hi; i++) {
      if (touched[i]) continue; // a more specific direct link, or an earlier Group's own cascade, already decided this one
      shouldSelect[i] = ongoing;
      touched[i] = true;
    }
  }
}

// Builds and applies the replacement selection for category: every
// entity whose own direct link is ongoing, plus - for one of
// PHASE_RATIO_CATEGORIES' own 5 categories specifically, and only for
// anything left undecided after that direct pass - whatever
// ongoingGroupCascadeForCategory() above resolves from a linking Group.
// Returns how many entities ended up selected, same "report the count"
// shape every scheduleXxx() sweep in this codebase already returns
// (scheduleShading.pde's own syncPhaseRatioSweep(), in particular) - 0
// both when nothing in this category is linked at all and when every
// linked entity's own Activity turned out not to be ongoing.
//
// "group" itself is accepted too (Select All Ongoing Groups,
// scheduleMenuActions.pde) - direct links only, deliberately skipping
// the cascade step entirely: a Group is never itself a member of
// another Group in this codebase (only Faces/Polylines/Solids/Model1Ds/
// Model2Ds are, via groupMemberRange()'s own per-category ranges), so
// there is no "containing Group" to cascade FROM for a Group target -
// categoryHasPhaseRatio()'s own category list (scheduleShading.pde)
// already draws exactly this line for the same reason (a Group has no
// phaseRatio of its own to drive directly either), so it's reused here
// rather than duplicating that same 5-category check.
int selectOngoingEntitiesOfCategory (String category, float asOfDays) {
  int count = extraParamsEntityCountForCategory(category);
  boolean[] touched = new boolean[count];
  boolean[] shouldSelect = new boolean[count];

  for (int i = 0; i < count; i++) {
    int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget(category, i));
    if (activityIndex < 0) continue;
    touched[i] = true;
    shouldSelect[i] = allActivities.isOngoingAsOf(activityIndex, asOfDays);
  }

  if (categoryHasPhaseRatio(category)) {
    ongoingGroupCascadeForCategory(category, touched, shouldSelect, asOfDays);
  }

  IntList ids = new IntList();
  for (int i = 0; i < count; i++) if (shouldSelect[i]) ids.append(i);

  setExtraParamsSelectionArrayFor(category, ids.array());
  switch_category(extraParamsObjectTypeForCategory(category));

  return ids.size();
}

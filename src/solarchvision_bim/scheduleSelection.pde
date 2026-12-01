// "Select every entity whose linked Activity is in progress/completed/
// not started" - the selection counterpart to
// scheduleShading.pde's own Phase Ratio sync, deliberately reusing that
// file's exact same two building blocks: PHASE_RATIO_CATEGORIES (the 5
// categories that can drive something from a linked Activity at all -
// "group" itself cascades but is never a target) and groupMemberRange()
// (a Group's own [start,stop] member range for one of those 5
// categories). The three statuses themselves are
// Activities.isInProgressAsOf()/isCompletedAsOf()/isNotStartedAsOf()
// (activities.pde) - not re-defined here, and not reinvented per
// category either: every "select X Y" command below (and its own
// scheduleMenuActions.pde wrapper) funnels through the one
// ActivityStatusPredicate-driven engine just below.
//
// Same "most specific link wins" precedence as scheduleShading.pde's
// own syncGroupCascade() (see that function's own header comment for
// the full reasoning): an entity with its own direct "activityId" link
// is judged by THAT link's own verdict alone, full stop - a linking
// Group's own verdict never overrides it, whatever that Group's verdict
// happens to be. Only an entity with no direct link of its own inherits
// one from whichever Group links it, in Group index order (first linked
// Group wins, same deterministic "index order decides" shape as the
// Phase Ratio cascade).
//
// Each "select X Y" command REPLACES that category's whole current
// selection outright - same "a command decides the selection outright"
// shape Select3D.selectAll()/selectAllOfCategory() (mouseClicked.pde)
// already have, not an add-to/toggle operation.

// One yes/no question about a linked Activity, asked at a given
// as-of-days value - Activities.isInProgressAsOf()/isCompletedAsOf()/
// isNotStartedAsOf() are each a valid "matches" implementation. Same
// "plug in which derivation to use" shape scheduleShading.pde's own
// LinkedActivityValue interface already has for its two sweeps (stored
// completion vs. as-of-date-derived) - this is that same idea, for a
// yes/no verdict instead of a 0..1 value.
interface ActivityStatusPredicate {
  boolean matches (int activityIndex, float asOfDays);
}

// Walks every Group that resolves a link (linkedActivityIndexForTarget(),
// scheduleLinking.pde), cascading predicate's own verdict for that
// Group's linked Activity into category's own member range
// (groupMemberRange(), scheduleShading.pde) - but only into a slot
// touched[i] doesn't already mark as decided (a more specific direct
// link, or an earlier, lower-index Group's own cascade). Mutates
// touched/shouldSelect in place, same "write-through record of what
// this cascade pass itself just set" shape scheduleShading.pde's own
// syncGroupCascade() already uses, just for one category and one
// predicate at a time (every "select X Y" command only ever needs its
// own single category/status pair, unlike the Phase Ratio sweep, which
// touches all 5 categories in the same single Ctrl+Z step).
void activityStatusGroupCascadeForCategory (String category, boolean[] touched, boolean[] shouldSelect, float asOfDays, ActivityStatusPredicate predicate) {
  for (int g = 0; g < allGroups.num; g++) {
    int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("group", g));
    if (activityIndex < 0) continue;
    boolean matches = predicate.matches(activityIndex, asOfDays);

    int[] range = groupMemberRange(g, category);
    int lo = max(0, range[0]);
    int hi = min(range[1], touched.length - 1);
    for (int i = lo; i <= hi; i++) {
      if (touched[i]) continue; // a more specific direct link, or an earlier Group's own cascade, already decided this one
      shouldSelect[i] = matches;
      touched[i] = true;
    }
  }
}

// Builds and applies the replacement selection for category: every
// entity whose own direct link satisfies predicate, plus - for one of
// PHASE_RATIO_CATEGORIES' own 5 categories specifically, and only for
// anything left undecided after that direct pass - whatever
// activityStatusGroupCascadeForCategory() above resolves from a linking
// Group. Returns how many entities ended up selected, same "report the
// count" shape every scheduleXxx() sweep in this codebase already
// returns (scheduleShading.pde's own syncPhaseRatioSweep(), in
// particular) - 0 both when nothing in this category is linked at all
// and when every linked entity's own Activity turned out not to match.
//
// "group" itself is accepted too (Select All In Progress/Completed/Not
// Started Groups, scheduleMenuActions.pde) - direct links only, deliberately
// skipping the cascade step entirely: a Group is never itself a member
// of another Group in this codebase (only Faces/Polylines/Solids/
// Model1Ds/Model2Ds are, via groupMemberRange()'s own per-category
// ranges), so there is no "containing Group" to cascade FROM for a
// Group target - categoryHasPhaseRatio()'s own category list
// (scheduleShading.pde) already draws exactly this line for the same
// reason (a Group has no phaseRatio of its own to drive directly
// either), so it's reused here rather than duplicating that same
// 5-category check.
// The per-entity verdict itself, factored out of
// selectEntitiesOfCategoryByActivityStatus() below so filterNonCriticalFromCurrentSelection()
// (further down) can reuse the exact same direct-link/Group-cascade
// precedence against an EXISTING selection, rather than against "every
// entity category has" the way a "Select All X" command's own full
// replace needs. Index i of the returned array is exactly
// extraParamsEntityCountForCategory(category)-sized, true where that
// entity (by direct link, or by Group cascade for one of
// PHASE_RATIO_CATEGORIES' own 5 categories) satisfies predicate.
boolean[] activityStatusShouldSelectArrayForCategory (String category, float asOfDays, ActivityStatusPredicate predicate) {
  int count = extraParamsEntityCountForCategory(category);
  boolean[] touched = new boolean[count];
  boolean[] shouldSelect = new boolean[count];

  for (int i = 0; i < count; i++) {
    int activityIndex = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget(category, i));
    if (activityIndex < 0) continue;
    touched[i] = true;
    shouldSelect[i] = predicate.matches(activityIndex, asOfDays);
  }

  if (categoryHasPhaseRatio(category)) {
    activityStatusGroupCascadeForCategory(category, touched, shouldSelect, asOfDays, predicate);
  }

  return shouldSelect;
}

int selectEntitiesOfCategoryByActivityStatus (String category, float asOfDays, ActivityStatusPredicate predicate) {
  boolean[] shouldSelect = activityStatusShouldSelectArrayForCategory(category, asOfDays, predicate);

  IntList ids = new IntList();
  for (int i = 0; i < shouldSelect.length; i++) if (shouldSelect[i]) ids.append(i);

  setExtraParamsSelectionArrayFor(category, ids.array());
  switch_category(extraParamsObjectTypeForCategory(category));

  return ids.size();
}

// The five status-specific entry points scheduleMenuActions.pde's own
// "Select All In Progress/Completed/Not Started/On Hold/Delayed X"
// wrappers call - each just selectEntitiesOfCategoryByActivityStatus()
// above with the matching Activities predicate plugged in, kept as
// their own named functions (rather than exposing the generic
// predicate-taking engine itself as what every command calls directly)
// so a call site reads "select the in progress ones", not an inline
// lambda repeated once per category.
//
// In Progress/Not Started each AND their own isXAsOf() with
// !isOnHoldAsOf() - the design decision settled before On Hold existed
// at all: a paused Activity is never also "in progress" (or "not
// started") for these commands' own purposes, whatever its
// Schedule/Actual dates alone would otherwise say. isOnHoldAsOf()
// itself needs no such exclusion the other way - an Activity that was
// never put on hold always reads isOnHoldAsOf() == false, so
// selectOnHoldEntitiesOfCategory() below already selects nothing for it
// without having to check the other four at all.
//
// Completed ANDs with !isOnHoldAsOf() for the same reason, plus
// !isDelayedAsOf() - settled when Delayed was added: isCompletedAsOf()
// on its own still silently counts an Activity as finished purely
// because asOfDays has reached its Schedule Finish with nothing on
// record to say otherwise (see isCompletedAsOf()'s own header comment).
// isDelayedAsOf() (activities.pde) is exactly that same "nothing on
// record" condition read the other way - overdue, not done - so
// excluding it here keeps "Select All Completed X" meaning only
// actually-finished-or-still-genuinely-on-schedule, the same way
// excluding On Hold already kept it from counting a paused Activity.
//
// Delayed ANDs its own isDelayedAsOf() with !isOnHoldAsOf() too, same
// On-Hold-wins rule as In Progress/Not Started above - a paused
// Activity reads as "On Hold", never also "Delayed", whatever asOfDays
// says about its Schedule Finish.
int selectInProgressEntitiesOfCategory (String category, float asOfDays) {
  return selectEntitiesOfCategoryByActivityStatus(category, asOfDays, (activityIndex, days) -> allActivities.isInProgressAsOf(activityIndex, days) && !allActivities.isOnHoldAsOf(activityIndex, days));
}

int selectCompletedEntitiesOfCategory (String category, float asOfDays) {
  return selectEntitiesOfCategoryByActivityStatus(category, asOfDays, (activityIndex, days) -> allActivities.isCompletedAsOf(activityIndex, days) && !allActivities.isOnHoldAsOf(activityIndex, days) && !allActivities.isDelayedAsOf(activityIndex, days));
}

int selectNotStartedEntitiesOfCategory (String category, float asOfDays) {
  return selectEntitiesOfCategoryByActivityStatus(category, asOfDays, (activityIndex, days) -> allActivities.isNotStartedAsOf(activityIndex, days) && !allActivities.isOnHoldAsOf(activityIndex, days));
}

int selectOnHoldEntitiesOfCategory (String category, float asOfDays) {
  return selectEntitiesOfCategoryByActivityStatus(category, asOfDays, (activityIndex, days) -> allActivities.isOnHoldAsOf(activityIndex, days));
}

int selectDelayedEntitiesOfCategory (String category, float asOfDays) {
  return selectEntitiesOfCategoryByActivityStatus(category, asOfDays, (activityIndex, days) -> allActivities.isDelayedAsOf(activityIndex, days) && !allActivities.isOnHoldAsOf(activityIndex, days));
}

// Critical Path is a different kind of attribute than the five above -
// a schedule-wide, zero-or-negative-total-float verdict from the last
// completed computeCriticalPath() pass (criticalPath.pde), not anything
// derived from the project's own current As-Of Date. Settled design:
// this reads ONLY the cached UI_rollout.criticalPathResult - whatever
// "Compute Critical Path" last actually computed - rather than running
// computeCriticalPath() fresh itself. Selects nothing (not an error) on
// a project where that's never been run yet (criticalPathResult still
// null), and nothing either if the last run found a cycle
// (result.hasCycle - CriticalPathResult's own header comment, criticalPath.pde,
// on why critical[] is never true for any Activity in that case).
// activityIndex is also bounds-checked against result.num - a later
// Activity created after that last computation has no slot in this
// (now-stale) result at all, so it reads as "not critical" rather than
// risking an out-of-range read.
//
// No On-Hold/Delayed exclusion the other four commands have - Critical
// is purely "zero or negative float in the network", orthogonal to
// "where are we right now" - an Activity can be Critical AND In Progress,
// Critical AND On Hold, Critical AND Delayed, all at once, same asOfDays
// parameter this shares with the others left genuinely unused here
// (ActivityStatusPredicate's own shape still takes it, even though this
// one predicate has no use for it).
//
// isActivityCriticalInCachedResult() just below is the actual verdict,
// factored out so filterNonCriticalFromCurrentSelection() (further down)
// can share it exactly rather than re-deriving "critical, per the
// cached result" a second time.
boolean isActivityCriticalInCachedResult (int activityIndex) {
  CriticalPathResult result = UI_rollout.criticalPathResult;
  return result != null && !result.hasCycle && activityIndex >= 0 && activityIndex < result.num && result.critical[activityIndex];
}

int selectCriticalEntitiesOfCategory (String category) {
  return selectEntitiesOfCategoryByActivityStatus(category, 0, (activityIndex, days) -> isActivityCriticalInCachedResult(activityIndex));
}

// "Filter Non-Critical From Selection" (menu name - the function itself
// keeps the "Critical" framing below, since that's what it computes
// against; the menu name instead names what the command actually
// REMOVES, since "filter X from Y" reads in English as removing X -
// here it's non-critical entities that get removed, critical ones that
// stay, so naming it that way avoids reading backwards) - narrows
// WHATEVER is currently selected (any mix of categories/entities at
// once - currentExtraParamsSelectionList(), extraParamsSelection.pde,
// the exact same cross-category selection "Link Current Selection"
// (scheduleMenuActions.pde) already acts on) down to just the entities
// isActivityCriticalInCachedResult() above calls critical, DROPPING
// everything else from the selection outright - including anything
// with no Activity link at all (that reads false too, same as every
// "Select All Critical X" command already treats an unlinked entity).
//
// Deliberately different shape from every "Select All X"/"Select All
// Critical X" command above: this NARROWS an existing selection rather
// than REPLACING one category's whole selection, so it touches every
// category the current selection actually spans (not just one), it
// never adds anything that wasn't already selected, and it never calls
// switch_category() - collapsing a selection that already spans several
// categories down to whichever one happened to be checked last would
// defeat the entire point of "narrow what I've got", the same reasoning
// "Link Current Selection" itself never calls switch_category() either.
//
// activityStatusShouldSelectArrayForCategory() above (shared with
// selectEntitiesOfCategoryByActivityStatus()) supplies the exact same
// direct-link-wins/Group-cascade precedence this file's "Select All X"
// commands already use - computed once per category actually present
// in the current selection (cached in verdictByCategory below), not
// once per selected entity, since every entity in the same category
// shares the same full verdict array.
//
// Returns how many entities remain selected afterward, across every
// category combined - same "report the count" shape every scheduleXxx()
// sweep in this file already returns.
int filterNonCriticalFromCurrentSelection () {
  java.util.HashMap<String, boolean[]> verdictByCategory = new java.util.HashMap<String, boolean[]>();
  java.util.HashMap<String, IntList> keptIdsByCategory = new java.util.HashMap<String, IntList>();

  for (ExtraParamsSelectionTarget t : currentExtraParamsSelectionList()) {
    boolean[] shouldSelect = verdictByCategory.get(t.category);
    if (shouldSelect == null) {
      shouldSelect = activityStatusShouldSelectArrayForCategory(t.category, 0, (activityIndex, days) -> isActivityCriticalInCachedResult(activityIndex));
      verdictByCategory.put(t.category, shouldSelect);
    }
    if (t.index < 0 || t.index >= shouldSelect.length || !shouldSelect[t.index]) continue; // not critical - dropped

    IntList kept = keptIdsByCategory.get(t.category);
    if (kept == null) { kept = new IntList(); keptIdsByCategory.put(t.category, kept); }
    kept.append(t.index);
  }

  int totalKept = 0;
  for (String category : EXTRAPARAMS_CATEGORIES) {
    IntList kept = keptIdsByCategory.get(category);
    int[] ids = (kept == null) ? new int[0] : kept.array();
    setExtraParamsSelectionArrayFor(category, ids);
    totalKept += ids.length;
  }

  return totalKept;
}

// Replaces the ENTIRE current 3D-scene selection, across every one of
// EXTRAPARAMS_CATEGORIES' own 8 categories at once, with every entity
// linked (directly, or - for one of PHASE_RATIO_CATEGORIES' own 5
// categories - via a linking Group's own cascade, same precedence every
// "Select All X" command above already uses) to ANY Activity in
// activityIndices. "Select Immediate Successors"/"Select All
// Successors" (scheduleMenuActions.pde) are both rooted at a single
// currently selected Activity, not any one object category - there is
// no one category to replace, so every category gets its own full
// replace in the same pass instead, same "touch every category the
// selection could span" shape filterNonCriticalFromCurrentSelection()
// above already has, just REPLACING each category's own selection
// outright (this is a "Select", not a "Filter") rather than narrowing
// whatever happened to already be selected. Never calls
// switch_category() for the same reason that function never does
// either - collapsing a selection spanning several categories down to
// whichever one happened to be checked last would defeat the point.
// Returns how many entities ended up selected in total, across every
// category combined.
int selectEntitiesAcrossAllCategoriesLinkedToAnyOf (java.util.Set<Integer> activityIndices) {
  ActivityStatusPredicate predicate = (activityIndex, days) -> activityIndices.contains(activityIndex);

  int totalSelected = 0;
  for (String category : EXTRAPARAMS_CATEGORIES) {
    boolean[] shouldSelect = activityStatusShouldSelectArrayForCategory(category, 0, predicate);
    IntList ids = new IntList();
    for (int i = 0; i < shouldSelect.length; i++) if (shouldSelect[i]) ids.append(i);
    setExtraParamsSelectionArrayFor(category, ids.array());
    totalSelected += ids.size();
  }
  return totalSelected;
}

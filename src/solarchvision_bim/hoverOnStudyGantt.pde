// Hover for the Gantt board's own Activity bars (plotGantt(),
// viewport2D.pde) - same point-in-rect pattern as drawProbs()'s own
// hover (hoverOnStudyProbs.pde): each Activity's live schedule bar is
// an actual filled rectangle with its own screen-space area, so hover
// here is a plain point-in-rect test against that rectangle, no hit
// radius or nearest-match logic needed. Only Activities with a live
// bar drawn (rowHasBar[a], plotGantt()'s own local array - an Activity
// with neither Planned Start nor Finish set has no bar to hover at
// all) get one of these; WBS/bucket rows and baseline-only outlines
// aren't hoverable.
class GanttActivityHoverBox {
  float screenX1, screenY1, screenX2, screenY2; // this bar's own screen-space rectangle - order not assumed, min()/max() applied at hit-test time
  String activityName;
  float scheduleStart, scheduleFinish; // raw day-count floats (Activities.ymdFromDays()'s own argument) - formatted at placement time via ganttActivityDateText() (scheduleGantt.pde), not here, same as every other hover box in this codebase keeps its own values raw and formats only when actually shown
  float completionFraction; // 0..1, allActivities.getCompletion()'s own range
  boolean critical; // true when Critical Path (criticalPathResult, UI_rollout's own cached field) flags this Activity - the same red/blue bar-color test plotGantt() itself already applies
}

// Returns the Activity bar the mouse is over, or null if it isn't over
// any of this pass's bars. A plain point-in-rect test, tried against
// every recorded box - one per Activity with a live schedule bar drawn
// this pass, never overlapping another (one bar per row, rows never
// share a Y) - so at most one can ever match; first match found is
// returned rather than searching for a "nearest" one.
GanttActivityHoverBox studyGanttHover_hitTest (int xMouse, int yMouse) {
  if (STUDY.ganttHoverBoxes == null) return null;

  float graphicsX = (xMouse - STUDY.cX) * STUDY.ImageScale;
  float graphicsY = (yMouse - STUDY.cY) * STUDY.ImageScale;

  for (GanttActivityHoverBox box : STUDY.ganttHoverBoxes) {
    float xLo = min(box.screenX1, box.screenX2);
    float xHi = max(box.screenX1, box.screenX2);
    float yLo = min(box.screenY1, box.screenY2);
    float yHi = max(box.screenY1, box.screenY2);

    if (graphicsX < xLo || graphicsX > xHi || graphicsY < yLo || graphicsY > yHi) continue;

    return box;
  }

  return null;
}

// Draws the hover box - the Activity's own name, its Planned Start/
// Finish dates, its completion percentage, and a "Critical Path" flag
// when Critical Path marks it so. Same box sizing/positioning/edge-
// drawing as every other STUDY hover feature (queueHover(), hover.pde).
void placeGanttHoverBox (int xMouse, int yMouse, GanttActivityHoverBox box) {
  ArrayList<String> lineList = new ArrayList<String>();
  lineList.add(box.activityName);
  lineList.add(___divider___);
  lineList.add("Start: " + ganttActivityDateText(box.scheduleStart));
  lineList.add("Finish: " + ganttActivityDateText(box.scheduleFinish));
  lineList.add("Completion: " + nf(box.completionFraction * 100, 1, 1) + "%");
  if (box.critical) lineList.add("Critical Path");

  String[] lines = lineList.toArray(new String[0]);

  float destX = STUDY.cX, destY = STUDY.cY;
  float destW = STUDY.dX / STUDY.ImageScale, destH = STUDY.dY / STUDY.ImageScale;

  queueHover(xMouse, yMouse, lines, destX, destY, destW, destH, studyPlacedHoverBoxes, studyPendingHoverBoxes);
}

// Gantt chart (PARENT_SCHEDULE/CHILD_SCHEDULE_GANTT, uiRollout.pde) - a
// project-wide, read-only timeline view over every non-deleted
// Activity, grouped by WBS exactly like the Activities tab's own tree
// (scheduleExplorer.pde), but drawn as one shared date axis with a bar
// per Activity instead of a nested, collapsible list. Same split this
// file's own sibling pure-data files (criticalPath.pde, resources.pde,
// scheduleExplorer.pde) already follow: pure data-prep lives here,
// testable directly (GanttTest.java), with no Processing drawing calls
// at all; the actual rect()/line()/text() drawing lives in
// uiRollout.pde's own drawScheduleGanttTab(), which just walks whatever
// this file returns. The dependency-arrow connector's own path geometry
// (computeGanttLinkPath(), near the bottom of this file) is shared the
// same way with viewport2D.pde's own plotGantt() - both tabs draw the
// exact same bar/baseline/link shapes, so the one math lives here once
// rather than as two independently-maintained copies, one per canvas.
//
// Never saved to the project file and nothing here mutates anything -
// same "read-only, recomputed fresh every draw" shape Critical Path's
// own drawScheduleCriticalPathTab() already has, except there's no
// explicit "Compute" trigger needed here: unlike Critical Path (an O(V+E)
// topological sort worth gating behind a button) or Resource
// Overallocation (an O(days * assignments) sweep), a Gantt chart is just
// a straight read of each Activity's own already-stored fields, cheap
// enough to recompute every frame the same way the Activities tab's own
// tree already does.

// The whole row list, fully expanded (every WBS node and every
// non-deleted Activity shown) - unlike the Activities tab's own
// collapsible tree, a Gantt chart's whole point is to show every
// Activity against one shared timeline at once, so there is no collapse
// state to respect here. Reuses buildScheduleExplorerRows() itself
// (scheduleExplorer.pde) rather than re-implementing the same WBS-walk,
// cycle-guard and "No WBS" bucket logic a second time - just feeds it a
// synthetic "every WBS node is expanded" key set instead of whatever the
// Activities tab's own real expand/collapse state (scheduleExplorerExpandedKeys,
// uiRollout.pde) currently holds.
ArrayList<ScheduleExplorerRow> buildGanttRows () {
  java.util.HashSet<String> allExpanded = new java.util.HashSet<String>();
  for (int i = 0; i < allWbsNodes.num; i++) allExpanded.add("wbs:" + i);
  return buildScheduleExplorerRows(allExpanded);
}

// [minDay, maxDay] across every non-deleted Activity's own
// scheduleStart/scheduleFinish AND both baseline slots - a baseline bar
// lying outside the live schedule's own range (e.g. the project has
// slipped later than originally planned) still has to fit on the axis
// rather than being silently clipped, so all three pairs feed the same
// range. Each pair uses the exact "0 on both ends means not set"
// convention resources.pde's own computeResourceOverallocation() (and
// this class's own header comment) already establishes - a single 0
// (only Start or only Finish, not both) is still a real date, same as
// everywhere else in this codebase; a milestone Activity (Start ==
// Finish, both non-zero) is a legitimate single-day pair too.
// Returns null when no Activity has any date set at all - the "nothing
// to show yet" case drawScheduleGanttTab() turns into its own message,
// the same shape computeCriticalPath()'s own empty/hasCycle cases
// already get turned into messages by drawScheduleCriticalPathTab().
float[] ganttDateRangeDays () {
  boolean any = false;
  float minDay = 0, maxDay = 0;

  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;

    float[][] pairs = {
      { allActivities.getScheduleStart(a), allActivities.getScheduleFinish(a) },
      { allActivities.getBaseline1Start(a), allActivities.getBaseline1Finish(a) },
      { allActivities.getBaseline2Start(a), allActivities.getBaseline2Finish(a) }
    };

    for (float[] p : pairs) {
      if (p[0] == 0 && p[1] == 0) continue; // "not set" - see this function's own header comment

      float lo = min(p[0], p[1]);
      float hi = max(p[0], p[1]);
      if (!any) {
        minDay = lo;
        maxDay = hi;
        any = true;
      } else {
        minDay = min(minDay, lo);
        maxDay = max(maxDay, hi);
      }
    }
  }

  if (!any) return null;
  if (maxDay <= minDay) maxDay = minDay + 1; // avoid a zero-width axis for a single-day/single-milestone project
  return new float[]{ minDay, maxDay };
}

// Maps a day-count to a 0..1 fraction of the way across [range[0],
// range[1]] - the one piece of axis math shared by every bar, baseline
// bar, dependency-arrow endpoint and overallocation tick
// drawScheduleGanttTab() draws, kept here so it's covered by the same
// tests as the range computation above rather than hand-verified only
// visually. Clamped to 0..1 so a date that - despite ganttDateRangeDays()'s
// own best effort - still falls outside the axis (can't currently
// happen given how that range is built, but a future caller passing its
// own narrower range should degrade to "pinned at the edge" rather than
// draw off-panel) never produces a wild x position.
float ganttXFraction (float day, float[] range) {
  float span = range[1] - range[0];
  if (span <= 0) return 0;
  return constrain((day - range[0]) / span, 0, 1);
}

// Every day, across every Resource, that computeResourceOverallocation()'s
// own result flagged as overallocated - deduplicated and sorted, so
// drawScheduleGanttTab() can draw one axis tick per overallocated day
// rather than one per (day, Resource) pair (a day two Resources are both
// overallocated on would otherwise draw twice, overlapping). null result
// (not yet computed this session, same as Critical Path's own
// criticalPathResult) yields an empty list, not an error - the axis
// simply draws no overallocation ticks until someone runs Check Resource
// Overallocation, the same "nothing to show yet, not broken" shape as
// this file's own ganttDateRangeDays() returning null.
ArrayList<Integer> ganttOverallocatedDaysFlat (ResourceOverallocationResult result) {
  java.util.TreeSet<Integer> days = new java.util.TreeSet<Integer>();
  if (result != null) {
    for (ArrayList<Integer> perResource : result.overallocatedDays) {
      for (int d : perResource) days.add(d);
    }
  }
  return new ArrayList<Integer>(days);
}

// One segment of a Gantt dependency-link connector path, in the order
// drawn: either a straight line to (x,y) (isBezier false; cx1/cy1/cx2/
// cy2 unused) or a cubic Bezier to (x,y) via control points (cx1,cy1)
// and (cx2,cy2) (isBezier true) - the same vocabulary Processing's own
// vertex()/bezierVertex() calls use inside a beginShape()/endShape()
// path, so a caller just replays each segment in order onto whichever
// canvas it owns.
class GanttLinkSegment {
  boolean isBezier;
  float cx1, cy1, cx2, cy2, x, y;

  GanttLinkSegment (float x, float y) {
    this.isBezier = false;
    this.x = x; this.y = y;
    this.cx1 = this.cy1 = this.cx2 = this.cy2 = 0;
  }

  GanttLinkSegment (float cx1, float cy1, float cx2, float cy2, float x, float y) {
    this.isBezier = true;
    this.cx1 = cx1; this.cy1 = cy1; this.cx2 = cx2; this.cy2 = cy2;
    this.x = x; this.y = y;
  }
}

// The full drawable path for one dependency-arrow connector between
// two Gantt bars, computed by computeGanttLinkPath() below. startX/
// startY is always the path's very first point (fromX,fromY) - a
// caller's own vertex(startX,startY) call, same as any Processing
// beginShape() path always needs its own first vertex() before any
// bezierVertex(). segments is everything the path does from there,
// ending at (toX,toY); arrowAngle is the direction (radians) the
// arrowhead triangle at (toX,toY) should point back from.
class GanttLinkPath {
  float startX, startY;
  ArrayList<GanttLinkSegment> segments = new ArrayList<GanttLinkSegment>();
  float arrowAngle;
}

// Appends the chained cubic-Bezier segments approximating a circular
// arc on circle (cx,cy,r), starting at startAngle (radians) and
// sweeping by sweep (radians, always >= 0) in direction dirSign (+1 =
// increasing angle, -1 = decreasing) - the path's current point must
// already be at (cx+r*cos(startAngle), cy+r*sin(startAngle)), same
// convention bezierVertex() itself always continues on from wherever a
// path already is. Splits into chunks of at most 90° each, using the
// standard circle-to-cubic-Bezier conversion (control-point length
// r*(4/3)*tan(chunkSweep/4) - which is exactly where the
// 0.5522847498 kappa constant used elsewhere in this codebase for an
// exact 90° chunk, tan(22.5°)*4/3, comes from in the first place -
// generalized here to any chunk angle up to 90° instead of only
// exactly 90°).
void appendGanttArc (GanttLinkPath path, float cx, float cy, float r, float startAngle, float sweep, int dirSign) {
  int steps = max(1, ceil(sweep / HALF_PI - 0.0001));
  float step = (sweep / steps) * dirSign;
  float a0 = startAngle;
  for (int i = 0; i < steps; i++) {
    float a1 = a0 + step;
    float clen = r * (4.0 / 3.0) * tan(step / 4.0);
    float p0x = cx + r * cos(a0), p0y = cy + r * sin(a0);
    float p3x = cx + r * cos(a1), p3y = cy + r * sin(a1);
    float p1x = p0x + clen * -sin(a0), p1y = p0y + clen * cos(a0);
    float p2x = p3x - clen * -sin(a1), p2y = p3y - clen * cos(a1);
    path.segments.add(new GanttLinkSegment(p1x, p1y, p2x, p2y, p3x, p3y));
    a0 = a1;
  }
}

// The positive angle (radians, in [0, TWO_PI)) traveled starting at a0
// and moving in direction dirSign (+1 increasing, -1 decreasing)
// before first reaching a1 - i.e. how far appendGanttArc(), above,
// needs to sweep to land exactly on a1.
float ganttSweepInDirection (float a0, float a1, int dirSign) {
  float diff = (a1 - a0) * dirSign;
  diff = diff % TWO_PI;
  if (diff < 0) diff += TWO_PI;
  return diff;
}

// The full dependency-arrow connector path between two Gantt bars -
// shared geometry for both drawScheduleGanttTab() (uiRollout.pde) and
// plotGantt() (viewport2D.pde), which used to each carry their own
// independently-maintained copy of this exact math (one in plain
// Processing calls, one prefixed with this.graphics.* for its own
// offscreen buffer) - a single pure function here can't drift out of
// sync between the two, and is directly unit-testable
// (GanttLinkGeometryTest.java) with no canvas or Processing runtime
// involved, unlike the draw calls themselves.
//
// fromX/fromY/toX/toY: the two bar edges the link actually runs
// between. ah: arrowhead size, also used as both straight stubs' own
// length (always full length - see "backward", below). r: the loop
// radius used only for a "backward" link.
//
// Each stub always runs its full length (ah) from the bar edge; the
// plain forward case is a single S-curve whose two control points sit
// at the same X (horizontal tangent at both ends). "backward" is
// broadened from "toX <= fromX" to "curveToX <= curveFromX": a forward
// link whose bars sit closer together than 2 stub lengths needs the
// same loop treatment as a genuinely backward one, since a plain
// S-curve's control points would otherwise sit too close together (near-
// vertical through the gap, cutting across the arrowhead's own side
// instead of entering flush through its back).
//
// A "backward" link is drawn via two equal circles (one hugging each
// stub's own far end). When they're far enough apart to have a real
// common tangent (dist > 2r), each circle is trimmed exactly at the
// point a single straight tangent line touches it, and that tangent
// bridges the two trim points - the two loops curve in OPPOSITE senses
// (source bulges toward the destination, destination bulges back
// toward the source), so the tangent that keeps the path moving
// smoothly through both trim points is the INTERNAL one: the common
// tangent that crosses the line between the two circle centers, same
// geometry as a crossed drive belt between two equal pulleys spinning
// opposite ways. When the gap is too tight for a real tangent to exist
// (dist <= 2r), this falls back to the plain double-quarter-circle loop
// bridged by its own small S-curve instead.
GanttLinkPath computeGanttLinkPath (float fromX, float fromY, float toX, float toY, float ah, float r) {
  float stubLen = ah;
  float curveFromX = fromX + stubLen;
  float curveToX = toX - stubLen;

  GanttLinkPath path = new GanttLinkPath();
  path.startX = fromX;
  path.startY = fromY;
  path.segments.add(new GanttLinkSegment(curveFromX, fromY));

  boolean backward = curveToX <= curveFromX;
  if (!backward) {
    float midX = (curveFromX + curveToX) / 2.0;
    path.segments.add(new GanttLinkSegment(midX, fromY, midX, toY, curveToX, toY));
    path.arrowAngle = (curveToX >= midX) ? 0 : PI;
  } else {
    int turnDir = (toY >= fromY) ? 1 : -1;

    float c1x = curveFromX, c1y = fromY + turnDir * r;
    float c2x = curveToX, c2y = toY - turnDir * r;
    float dx = c2x - c1x, dy = c2y - c1y;
    float dist = sqrt(dx * dx + dy * dy);

    if (dist > 2 * r) {
      float ux = dx / dist, uy = dy / dist;
      float nx = -uy, ny = ux;
      float tanLen = sqrt(dist * dist - 4 * r * r);
      float cosG = 2 * r / dist;
      float sinG = -turnDir * tanLen / dist;
      float vx = cosG * ux + sinG * nx;
      float vy = cosG * uy + sinG * ny;

      float t2x = c2x - r * vx, t2y = c2y - r * vy;

      float startAngle = -turnDir * HALF_PI; // angle of (curveFromX,fromY) on circle 1
      float t1Angle = atan2(vy, vx);
      float t2Angle = atan2(-vy, -vx); // diametrically opposite v on circle 2, by the equal-radii internal-tangent symmetry
      float endAngle = turnDir * HALF_PI; // angle of (curveToX,toY) on circle 2

      appendGanttArc(path, c1x, c1y, r, startAngle, ganttSweepInDirection(startAngle, t1Angle, turnDir), turnDir);
      path.segments.add(new GanttLinkSegment(t2x, t2y));
      appendGanttArc(path, c2x, c2y, r, t2Angle, ganttSweepInDirection(t2Angle, endAngle, -turnDir), -turnDir);
    } else {
      float k = 0.5522847498f; // standard cubic-Bezier circle-approximation constant
      float p1x = curveFromX, p1y = fromY + turnDir * 2 * r;
      float r1x = curveFromX + r, r1y = c1y;
      float p2x = curveToX, p2y = toY - turnDir * 2 * r;
      float l2x = curveToX - r, l2y = c2y;

      path.segments.add(new GanttLinkSegment(curveFromX + r * k, fromY, r1x, r1y - turnDir * r * k, r1x, r1y));
      path.segments.add(new GanttLinkSegment(r1x, r1y + turnDir * r * k, p1x + r * k, p1y, p1x, p1y));
      float midX = (p1x + p2x) / 2.0;
      path.segments.add(new GanttLinkSegment(midX, p1y, midX, p2y, p2x, p2y));
      path.segments.add(new GanttLinkSegment(p2x - r * k, p2y, l2x, l2y - turnDir * r * k, l2x, l2y));
      path.segments.add(new GanttLinkSegment(l2x, l2y + turnDir * r * k, curveToX - r * k, toY, curveToX, toY));
    }
    path.arrowAngle = 0;
  }

  path.segments.add(new GanttLinkSegment(toX, toY));
  return path;
}

// Formats a single Activity schedule date (Activities.ymdFromDays()'s
// own day-count float argument) as "YYYY-MM-DD", the same format every
// other schedule date in this codebase already uses (this board's own
// date-range header in uiRollout.pde, Critical Path's own early/late
// dates, etc. - all built the same way: ymdFromDays() then
// nf(y,4)+"-"+nf(m,2)+"-"+nf(d,2)) - or "(not set)" when the day count
// is exactly 0, matching scheduleModifyActivityDateField()'s
// (uiRollout.pde) own "not set" convention for the same 0-means-unset
// dates. Pulled out as its own pure function, callable without any
// canvas/Processing drawing calls, so the Gantt hover tooltip
// (hoverOnStudyGantt.pde) can use it directly - the same shared-data-
// prep split this whole file already keeps for everything else drawn
// on a Gantt board.
String ganttActivityDateText (float days) {
  if (days == 0) return "(not set)";
  int[] ymd = new int[3];
  allActivities.ymdFromDays((int) days, ymd);
  return nf(ymd[0], 4) + "-" + nf(ymd[1], 2) + "-" + nf(ymd[2], 2);
}

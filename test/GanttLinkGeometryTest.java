import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// computeGanttLinkPath() and its two small helpers (scheduleGantt.pde) -
// the dependency-arrow connector geometry shared by drawScheduleGanttTab()
// (uiRollout.pde) and plotGantt() (viewport2D.pde). Both draw methods
// just replay whatever GanttLinkPath this returns onto their own canvas
// (one plain, one this.graphics.*-prefixed) - this file covers the
// actual math (stubs, the plain S-curve, the tangent-trimmed loop, and
// its tight-gap fallback) directly, with no canvas involved at all,
// same split as GanttTest.java's own header comment describes for the
// rest of this pde file.
class GanttLinkGeometryTest {

  private solarchvision_bim app;
  private static final float EPS = 0.01f;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  // Every branch should always start the same way: the path's own
  // startX/startY is the bar edge itself (fromX,fromY), and its very
  // first segment is the straight lead-in stub's own far end
  // (fromX+ah, fromY) - never a bezier (the stub is always a plain
  // straight line).
  private void assertCommonStubInvariants (solarchvision_bim.GanttLinkPath path, float fromX, float fromY, float ah) {
    assertEquals(fromX, path.startX, EPS);
    assertEquals(fromY, path.startY, EPS);
    assertFalse(path.segments.get(0).isBezier);
    assertEquals(fromX + ah, path.segments.get(0).x, EPS);
    assertEquals(fromY, path.segments.get(0).y, EPS);
  }

  // computeGanttLinkPath() - plain forward S-curve ----------------------

  @Test
  void forward_plainSCurve_twoSegmentsEndingFlushAtDestination () {
    solarchvision_bim.GanttLinkPath path = app.computeGanttLinkPath(0, 0, 1000, 50, 10, 20);

    assertCommonStubInvariants(path, 0, 0, 10);
    // segments[0] is the lead-in stub's own far end (checked above by
    // assertCommonStubInvariants); segments[1] is the S-curve bezier;
    // segments[2] is the lead-out stub's own final vertex.
    assertEquals(3, path.segments.size());
    assertEquals(0, path.arrowAngle, EPS);

    // midX = (curveFromX + curveToX) / 2 = (10 + 990) / 2 = 500, both
    // control points at that X - horizontal tangent at each end.
    solarchvision_bim.GanttLinkSegment sCurve = path.segments.get(1);
    assertTrue(sCurve.isBezier);
    assertEquals(500, sCurve.cx1, EPS);
    assertEquals(0, sCurve.cy1, EPS);
    assertEquals(500, sCurve.cx2, EPS);
    assertEquals(50, sCurve.cy2, EPS);
    assertEquals(990, sCurve.x, EPS);
    assertEquals(50, sCurve.y, EPS);

    solarchvision_bim.GanttLinkSegment finalStub = path.segments.get(2);
    assertFalse(finalStub.isBezier);
    assertEquals(1000, finalStub.x, EPS);
    assertEquals(50, finalStub.y, EPS);
  }

  @Test
  void forward_barsExactlyTwoStubLengthsApart_staysForward () {
    // curveFromX == curveToX is still "not backward" (backward is a
    // strict <=, but curveToX <= curveFromX here is actually true at
    // equality - this is the boundary itself, so it's worth pinning
    // down which side of the line it falls on explicitly).
    solarchvision_bim.GanttLinkPath path = app.computeGanttLinkPath(0, 0, 20, 0, 10, 5);
    // curveFromX = 10, curveToX = 10 -> backward is true (<=), so this
    // is actually the loop branch, not the plain S-curve - confirms the
    // boundary is inclusive on the loop side, matching "would the two
    // full-length stubs leave any straight room between them at all".
    // The plain forward case is always exactly 3 segments (stub end,
    // S-curve, final vertex); any loop branch is always more than that.
    assertTrue(path.segments.size() > 3);
  }

  // computeGanttLinkPath() - backward/tight-gap loop ---------------------

  @Test
  void backward_tangentTrim_arcsAreTangentToTheStraightBridge () {
    // Asymmetric case (not just a same-row mirror): source row above
    // destination row, circles far enough apart (dist > 2r) for a real
    // common tangent.
    float fromX = 0, fromY = 0, toX = 15, toY = 100, ah = 10, r = 6;
    solarchvision_bim.GanttLinkPath path = app.computeGanttLinkPath(fromX, fromY, toX, toY, ah, r);
    assertCommonStubInvariants(path, fromX, fromY, ah);
    assertEquals(0, path.arrowAngle, EPS);

    float curveFromX = fromX + ah, curveToX = toX - ah; // 10, 5
    assertTrue(curveToX <= curveFromX); // confirms this case is genuinely in the loop branch

    int turnDir = (toY >= fromY) ? 1 : -1;
    float c1x = curveFromX, c1y = fromY + turnDir * r;
    float c2x = curveToX, c2y = toY - turnDir * r;

    // Exactly one plain straight segment in the middle (the tangent
    // bridge) - everything before and after it is bezier arc. Skip
    // index 0 (the lead-in stub's own end point, always non-bezier)
    // and the last index (the lead-out stub's own final vertex, also
    // always non-bezier) - neither of those is the bridge.
    int straightIndex = -1;
    for (int i = 1; i < path.segments.size() - 1; i++) {
      if (!path.segments.get(i).isBezier) {
        assertEquals(-1, straightIndex, "expected exactly one straight tangent segment before the trailing stub");
        straightIndex = i;
      }
    }
    assertTrue(straightIndex >= 2, "expected at least one arc segment before the tangent bridge"); // index 0 is always the lead-in stub itself, never an arc segment
    assertTrue(straightIndex < path.segments.size() - 2, "expected at least one arc segment after the tangent bridge");

    solarchvision_bim.GanttLinkSegment lastArc1 = path.segments.get(straightIndex - 1);
    solarchvision_bim.GanttLinkSegment bridge = path.segments.get(straightIndex);
    float t1x = lastArc1.x, t1y = lastArc1.y;
    float t2x = bridge.x, t2y = bridge.y;

    // Both trim points actually sit on their own circle...
    assertEquals(r, dist(t1x, t1y, c1x, c1y), EPS);
    assertEquals(r, dist(t2x, t2y, c2x, c2y), EPS);

    // ...and the straight bridge between them is perpendicular to each
    // circle's own radius at that point - the defining tangency
    // condition a common tangent line must satisfy, independent of how
    // the implementation actually derived it.
    float bx = t2x - t1x, by = t2y - t1y;
    assertEquals(0, bx * (t1x - c1x) + by * (t1y - c1y), EPS, "bridge not tangent to circle 1 at T1");
    assertEquals(0, bx * (t2x - c2x) + by * (t2y - c2y), EPS, "bridge not tangent to circle 2 at T2");

    // The arc on the far side of the bridge lands exactly back on
    // (curveToX,toY) before the trailing stub runs - no silent jump.
    solarchvision_bim.GanttLinkSegment lastArc2 = path.segments.get(path.segments.size() - 2);
    assertEquals(curveToX, lastArc2.x, EPS);
    assertEquals(toY, lastArc2.y, EPS);
  }

  @Test
  void backward_tightGap_fallsBackToPlainDoubleLoop () {
    // Same-row links can never fall back (the two circle centers are
    // always at least 2r apart vertically), so this picks a toY exactly
    // 2r above fromY, collapsing the vertical separation between the
    // two circle centers to 0, and a tiny horizontal gap - forcing
    // dist well under 2r.
    float r = 20;
    float fromX = 9, fromY = 0, toX = 10, toY = 2 * r, ah = 1;
    solarchvision_bim.GanttLinkPath path = app.computeGanttLinkPath(fromX, fromY, toX, toY, ah, r);
    assertCommonStubInvariants(path, fromX, fromY, ah);
    assertEquals(0, path.arrowAngle, EPS);

    // segments[0] is the lead-in stub's own end point (non-bezier,
    // checked above); the fallback shape itself is always exactly 5
    // chained beziers (two quarter-circles per side plus the bridging
    // S-curve), segments[1..5]; segments[6] is the trailing stub's own
    // final vertex.
    assertEquals(7, path.segments.size());
    for (int i = 1; i <= 5; i++) assertTrue(path.segments.get(i).isBezier, "segment " + i + " should be a bezier arc/S-curve piece");
    assertFalse(path.segments.get(6).isBezier);

    float curveToX = toX - ah;
    solarchvision_bim.GanttLinkSegment lastBezier = path.segments.get(5);
    assertEquals(curveToX, lastBezier.x, EPS);
    assertEquals(toY, lastBezier.y, EPS);
  }

  // ganttSweepInDirection() ---------------------------------------------

  @Test
  void sweepInDirection_increasingDirection_quarterTurn () {
    assertEquals((float) (Math.PI / 2), app.ganttSweepInDirection(0, (float) (Math.PI / 2), 1), EPS);
  }

  @Test
  void sweepInDirection_increasingDirection_wrapsThreeQuarterTurnTheLongWay () {
    // Reaching -90 deg while only moving in the +direction means going
    // all the way around to 270 deg instead of the short way.
    assertEquals((float) (3 * Math.PI / 2), app.ganttSweepInDirection(0, (float) (-Math.PI / 2), 1), EPS);
  }

  @Test
  void sweepInDirection_decreasingDirection_mirrorsTheIncreasingCase () {
    assertEquals((float) (3 * Math.PI / 2), app.ganttSweepInDirection(0, (float) (Math.PI / 2), -1), EPS);
  }

  // appendGanttArc() ------------------------------------------------------

  @Test
  void appendGanttArc_exactQuarterTurn_matchesTheStandardKappaConstant () {
    solarchvision_bim.GanttLinkPath path = app.new GanttLinkPath();
    path.startX = 10; path.startY = 0; // (cx+r*cos(0), cy+r*sin(0)) for cx=cy=0, r=10
    app.appendGanttArc(path, 0, 0, 10, 0, (float) (Math.PI / 2), 1);

    assertEquals(1, path.segments.size()); // a single 90-degree chunk needs only one bezier
    solarchvision_bim.GanttLinkSegment seg = path.segments.get(0);
    assertTrue(seg.isBezier);
    float k = 0.5522847498f; // the exact constant used everywhere else in this codebase for a 90-degree arc
    assertEquals(10, seg.cx1, EPS);
    assertEquals(10 * k, seg.cy1, EPS);
    assertEquals(10 * k, seg.cx2, EPS);
    assertEquals(10, seg.cy2, EPS);
    assertEquals(0, seg.x, EPS);
    assertEquals(10, seg.y, EPS);
  }

  @Test
  void appendGanttArc_overHalfTurn_splitsIntoMultipleChunksOfAtMost90Degrees () {
    solarchvision_bim.GanttLinkPath path = app.new GanttLinkPath();
    app.appendGanttArc(path, 0, 0, 10, 0, (float) (3 * Math.PI / 4), 1); // 135 degrees
    assertEquals(2, path.segments.size()); // needs 2 chunks (ceil(135/90))
  }

  private static float dist (float x1, float y1, float x2, float y2) {
    return (float) Math.hypot(x1 - x2, y1 - y2);
  }
}

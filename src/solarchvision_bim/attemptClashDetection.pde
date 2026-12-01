// "Select Likely Spatio-Temporal Clashes" - the third of the three follow-up ideas
// from the original "split activity / parallelize activity / clash
// detection" discussion, scoped (per discussion before this was built)
// to Polylines only, primarily for roads and tracks: a one-shot,
// non-mutating sweep over every pair of Polylines that (a) are each
// linked to a different Activity (scheduleLinking.pde) and (b) those
// Activities' own scheduled windows actually overlap - the "4D" half of
// "4D spatio-temporal clash detection" - reporting every pair whose
// geometry also comes within clearance distance of each other
// somewhere along their length - the "spatial" half.
//
// NON-MUTATING, ONE-SHOT, NOT LIVE - same three commitments
// computeCriticalPath() (criticalPath.pde) already makes, for the same
// reasons (that file's own header comment): attemptClashDetection()
// below never writes to allPolylines/allActivities/allLinks, nothing
// calls it automatically, and scheduleSelectLikelySpatioTemporalClashes()
// (scheduleMenuActions.pde) is the one explicit trigger - the
// rollout's own "Select Likely Spatio-Temporal Clashes" button
// (uiRollout.pde) and the matching menu/console action
// (uiMenuBar.pde/actions.pde). That wrapper also replaces the current
// 3D selection with every clashing Polyline found - this file itself
// stays non-mutating; the selection side-effect lives entirely in the
// wrapper, same split as everything else here. The
// result is held transiently on UI_rollout.clashDetectionResult,
// cleared (not recomputed) by any later Schedule edit
// (endScheduleChange(), globalFunctions.pde - an Activity's own dates
// changing can open or close a temporal overlap) or Scene3D edit
// (endScene3DChange(), globalFunctions.pde - a Polyline's own geometry,
// Activity link, or clashClearance override living in its extraParams
// can all change there) - never saved to the project file, same
// "recompute on demand" persistence choice Critical Path already took.
//
// WHY NOT intersect_segmentXsegment() (functions.pde): that function
// only ever returns a result when two segments truly meet, exactly,
// within floating-point tolerance - it returns "undefined" for two
// skew 3D segments that pass close by without ever touching, which is
// exactly the normal case for a road and a track crossing at different
// elevations that still genuinely conflict (one needs the other's
// active construction corridor clear). closestPoints_segmentXsegment()
// (functions.pde, added alongside this file) is the primitive this
// actually needs: always-defined minimum distance between two
// segments, clearance-threshold-based rather than touching-based.
//
// STRAIGHT CONTROL POLYGON OR TRUE TESSELLATED CURVE, BY CHOICE
// (originally settled as straight-only, revisited once
// Polylines.tessellatedVertices() existed to make the curve itself
// usable here too): clashUseTessellatedCurves (globalVariables.pde,
// off by default) decides whether a CURVE_SPLINE or isArc Polyline is
// tested on its raw, authored vertices (this.nodes, straight segments
// - exactly the same basis Polylines.draw()'s own OBJ export already
// treats as a Polyline's "real" geometry for that different purpose)
// or on its true tessellated curve (clashEffectiveVertices() below).
// Scoped to CURVE_SPLINE/Arc only, even with the toggle on - a plain
// CURVE_STRAIGHT Polyline's own separate weight-bulge (Polylines' own
// header comment: "straight segments, optionally bulged by weight")
// is a related but different mechanism this toggle deliberately
// leaves alone either way (settled in discussion: "just curve spline,
// arc"), and clashEffectiveVertices() always passes a
// bulgeWeightOverride of 0 even when it DOES tessellate a Spline/Arc -
// this file only ever wants that Polyline's plain centerline/true-arc
// shape, never a thickness-driven bulge on top of it. With the toggle
// off (the default), nothing here changes from how this feature
// originally shipped: cheaper, and a known, accepted tradeoff right
// near a curved Polyline's own vertex, where the straight control
// polygon can diverge slightly from the true rendered curve.
//
// UNLINKED POLYLINES ARE SKIPPED ENTIRELY: a Polyline with no resolved
// Activity link has no time window of its own, so it can't be tested
// "4D" at all - it's left out of the candidate list below rather than
// treated as always-present (which would turn this into a plain static
// clash check, a different, not-requested feature).
//
// SAME-ACTIVITY PAIRS ARE SKIPPED: two Polylines linked to the SAME
// Activity are one piece of work, not two trades competing for space -
// never tested against each other, whatever their geometry.
//
// CLEARANCE IS DIRECTIONAL - A BOX TEST, NOT A SPHERE TEST (revisited
// after shipping a single isotropic clearance: a road passing over a
// track on a bridge needs a modest VERTICAL clearance (soffit to
// track) but two roads running side by side at the same grade need a
// much larger HORIZONTAL one (lane/shoulder width), and there's no
// reason those two numbers should be equal). So every pair's own gap
// is decomposed into a horizontal component (distance in the XY
// plane, between the same pair of closest points the old single-
// distance check already found) and a vertical component (plain
// |Δz|), each checked against its OWN combined clearance - a pair
// clashes only when it's close on BOTH axes at once. Well separated
// vertically (even if horizontally tight - the bridge case) is fine;
// well separated horizontally (even if vertically tight - two roads at
// the same grade, far apart) is also fine. This is an intentional
// behavior change from the single-distance sphere test this feature
// originally shipped with, even where both clearances happen to be
// equal (a box and a sphere of the same radius don't contain the same
// points - a diagonal point can be inside the box on both axes while
// sitting outside the sphere) - simpler than trying to preserve the
// old sphere check as a fallback, and the box is the physically
// correct shape for two directional clearance requirements anyway.
//
// Both the horizontal and the vertical clearance follow the exact same
// "project-wide default plus optional per-Polyline override" shape:
// clashClearanceDefault/CLASH_CLEARANCE_KEY (horizontal - kept under
// its original, pre-existing name/key, least churn since it was
// already named generically) and clashVerticalClearanceDefault
// (globalVariables.pde)/CLASH_VERTICAL_CLEARANCE_KEY (vertical - new),
// both opaque-JSON-key overrides in that Polyline's own extraParams -
// same mechanism scheduleLinking.pde's own ACTIVITY_LINK_KEY already
// uses, so no new dedicated UI is needed for the override, only for
// the two project-wide defaults (drawScheduleClashDetectionTab(),
// uiRollout.pde). A pair's own combined clearance, on EACH axis
// separately, is still the SUM of each side's own effective clearance
// on that axis (override if set, else that axis's own project-wide
// default) - two corridors clash once they'd physically overlap, not
// just once their bare centerlines touch.
//
// REPORTING: ONE row per clashing Polyline PAIR, holding the single
// segment x segment combination with the smallest overall 3D distance
// (the SAME pair of closest points the old single-distance version
// tracked) - deliberately not one row per segment pair, and
// deliberately not a separate search for "the worst horizontal gap"
// and "the worst vertical gap" independently (those could come from
// two different segment pairs entirely, needing two locationOnA/
// locationOnB pairs instead of one - not attempted here: the single
// closest-3D-point pair is a good enough proxy for "where this pair's
// own worst conflict is" without that complexity). This is also what
// keeps a shared-or-near-shared vertex from ever producing duplicate
// report rows: several segment pairs around such a vertex may all
// independently compute the very same minimum distance (each one
// correctly clamped to that vertex), but taking a running minimum
// across them just returns that one value once, not a list to
// deduplicate.

// Opaque extraParams keys for a Polyline's own clearance overrides, in
// the same canonical units as clashClearanceDefault/
// clashVerticalClearanceDefault (plain meters) - see this file's own
// header comment above for why there's no new, dedicated UI for
// setting either one.
final static String CLASH_CLEARANCE_KEY = "clashClearance"; // horizontal - kept under its original name/key (pre-existing, before the horizontal/vertical split)
final static String CLASH_VERTICAL_CLEARANCE_KEY = "clashVerticalClearance";

// n's own effective HORIZONTAL clash clearance: its own
// CLASH_CLEARANCE_KEY override if its extraParams carries one, else
// the project-wide clashClearanceDefault (globalVariables.pde).
float effectivePolylineHorizontalClashClearance (int n) {
  JSONObject obj = allPolylines.getExtraParamsObject(n);
  if (obj.hasKey(CLASH_CLEARANCE_KEY)) return obj.getFloat(CLASH_CLEARANCE_KEY);
  return clashClearanceDefault;
}

// n's own effective VERTICAL clash clearance - same fallback shape as
// effectivePolylineHorizontalClashClearance() just above, its own
// separate key and default.
float effectivePolylineVerticalClashClearance (int n) {
  JSONObject obj = allPolylines.getExtraParamsObject(n);
  if (obj.hasKey(CLASH_VERTICAL_CLEARANCE_KEY)) return obj.getFloat(CLASH_VERTICAL_CLEARANCE_KEY);
  return clashVerticalClearanceDefault;
}

// Polyline p's own raw, authored vertex positions, as {x,y,z} float
// arrays, straight from this.nodes/allPoints - the straight-control-
// polygon basis this file always used before clashUseTessellatedCurves
// existed, and still the ONLY basis for anything that isn't a
// CURVE_SPLINE or Arc (clashEffectiveVertices() below is what decides
// between the two).
float[][] clashRawVertices (int p) {
  int n = allPolylines.nodes[p].length;
  float[][] verts = new float[n][];
  for (int j = 0; j < n; j++) {
    int vNo = allPolylines.nodes[p][j];
    verts[j] = new float[] { allPoints.getX(vNo), allPoints.getY(vNo), allPoints.getZ(vNo) };
  }
  return verts;
}

// Polyline p's own EFFECTIVE vertex chain for clash-testing purposes -
// either clashRawVertices(p) above, or, when clashUseTessellatedCurves
// is on AND p is actually CURVE_SPLINE or Arc, its true tessellated
// curve (Polylines.tessellatedVertices(), with a bulgeWeightOverride
// of 0 - this file's own header comment on why: the plain centerline/
// true-arc shape only, never a thickness-driven bulge on top of it,
// and never engaged at all for a plain CURVE_STRAIGHT Polyline's own
// separate weight-bulge). Called ONCE per linked Polyline per
// attemptClashDetection() run (below), not once per PAIR it takes part
// in - tessellating is real work, unlike a plain array copy.
float[][] clashEffectiveVertices (int p) {
  boolean curved = (allPolylines.getCurveType(p) == allPolylines.CURVE_SPLINE) || (allPolylines.getIsArc(p) == 1);
  if (clashUseTessellatedCurves && curved) {
    return allPolylines.tessellatedVertices(p, 0);
  }
  return clashRawVertices(p);
}

// Number of real, testable straight segments an effective vertex chain
// of length n actually has, for a Polyline whose own getClose() is
// close - n-1 for an open chain, or n (the closing segment from the
// last vertex back to the first included) for a closed one, same
// "close wraps the last segment back to vertex 0" convention
// Polylines.draw() itself already follows (true whether verts came
// from clashRawVertices() or from a tessellated curve - either way
// it's still just a chain of vertices to close()'s own wrap rule).
// 0 for a degenerate chain with fewer than 2 vertices (shouldn't
// normally happen, but defensive rather than throwing).
int clashSegmentCount (int n, int close) {
  if (n < 2) return 0;
  return (close == 1) ? n : (n - 1);
}

// One clashing Polyline pair, as reported - everything
// drawScheduleClashDetectionTab() (uiRollout.pde) needs to describe it
// to a person without re-deriving anything itself.
class ClashDetectionHit {
  int polylineA;
  int polylineB;
  int activityA;
  int activityB;
  float overlapStart; // max(both Activities' own scheduleStart) - the overlapping window's own start
  float overlapFinish; // min(both Activities' own scheduleFinish) - the overlapping window's own finish
  float[] locationOnA; // {x,y,z} - the point on Polyline A closest to Polyline B, at the pair's own overall-closest 3D point pair
  float[] locationOnB; // {x,y,z} - the mirror point on Polyline B
  float horizontalGap; // sqrt(dx^2+dy^2) between locationOnA/locationOnB - the XY-plane distance
  float verticalGap; // abs(dz) between locationOnA/locationOnB
  float requiredHorizontalClearance; // effectivePolylineHorizontalClashClearance(A) + effectivePolylineHorizontalClashClearance(B)
  float requiredVerticalClearance; // effectivePolylineVerticalClashClearance(A) + effectivePolylineVerticalClashClearance(B)
}

// One completed (or attempted) Select Likely Spatio-Temporal Clashes
// sweep - plain
// wrapper around the hit list so a null UI_rollout.clashDetectionResult
// can mean "never run this session" (drawScheduleClashDetectionTab()'s
// own distinction, same as UI_rollout.criticalPathResult's).
class ClashDetectionResult {
  java.util.ArrayList<ClashDetectionHit> hits = new java.util.ArrayList<ClashDetectionHit>();
}

// The algorithm itself - a pure function of allPolylines/allPoints/
// allActivities (via scheduleLinking.pde's own linkedActivityIndexForTarget())
// and the clearance globals above (no side effects, no UI_rollout
// write), same split computeCriticalPath() (criticalPath.pde) already
// establishes between the pure computation and its own thin
// scheduleSelectLikelySpatioTemporalClashes() action wrapper (scheduleMenuActions.pde).
//
// COMPLEXITY: O(linkedPolylines^2) pairs, each at worst
// O(segmentsA x segmentsB) - a plain nested sweep, not a bounding-box-
// pre-filtered or otherwise asymptotically cleverer one, same "a
// one-shot sweep, not a hot path" stance computeCriticalPath()/
// computeResourceOverallocation() already take. Fine for the road/
// track-count scale this app's own Polylines are modeled at; a
// bounding-box pre-filter per Polyline would be the first optimization
// if this ever needs one, not attempted here. With
// clashUseTessellatedCurves on, segmentsA/segmentsB can each be much
// larger than this Polyline's own raw vertex count (tessellation
// density is 2^(level+2) samples per curved segment) - no cap or
// bounding-box pre-filter is attempted for that either, same
// not-a-hot-path stance, just a real cost the toggle's own off-by-
// default choice (globalVariables.pde's own comment) already accounts
// for.
ClashDetectionResult attemptClashDetection () {
  ClashDetectionResult result = new ClashDetectionResult();

  int numPolylines = allPolylines.nodes.length;

  // Every Polyline index that resolves to a live, non-deleted linked
  // Activity (linkedActivityIndexForTarget() - scheduleLinking.pde -
  // already -1-safe for "unlinked" and for a dangling post-purge link)
  // - an unlinked Polyline has no time window of its own and is left
  // out entirely (this file's own header comment on why). Each one's
  // own EFFECTIVE vertex chain (clashEffectiveVertices() above) is
  // computed here, ONCE per Polyline - tessellating (when
  // clashUseTessellatedCurves is on) is real work, so this is never
  // redone per PAIR a Polyline happens to take part in.
  java.util.ArrayList<Integer> linkedPolylines = new java.util.ArrayList<Integer>();
  int[] linkedActivityOf = new int[numPolylines];
  java.util.HashMap<Integer, float[][]> effectiveVerticesOf = new java.util.HashMap<Integer, float[][]>();
  for (int p = 0; p < numPolylines; p++) {
    int act = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("polyline", p));
    linkedActivityOf[p] = act;
    if (act >= 0) {
      linkedPolylines.add(p);
      effectiveVerticesOf.put(p, clashEffectiveVertices(p));
    }
  }

  for (int ia = 0; ia < linkedPolylines.size(); ia++) {
    int pa = linkedPolylines.get(ia);
    int actA = linkedActivityOf[pa];
    float[][] vertsA = effectiveVerticesOf.get(pa);
    int segCountA = clashSegmentCount(vertsA.length, allPolylines.getClose(pa));
    if (segCountA == 0) continue; // degenerate Polyline - nothing to test

    for (int ib = ia + 1; ib < linkedPolylines.size(); ib++) {
      int pb = linkedPolylines.get(ib);
      int actB = linkedActivityOf[pb];

      if (actA == actB) continue; // one piece of work, not two trades competing for space - this file's own header comment

      float overlapStart = max(allActivities.getScheduleStart(actA), allActivities.getScheduleStart(actB));
      float overlapFinish = min(allActivities.getScheduleFinish(actA), allActivities.getScheduleFinish(actB));
      if (overlapStart > overlapFinish) continue; // no temporal overlap at all - a normal sequential handoff, not a clash

      float[][] vertsB = effectiveVerticesOf.get(pb);
      int segCountB = clashSegmentCount(vertsB.length, allPolylines.getClose(pb));
      if (segCountB == 0) continue;

      float best = Float.POSITIVE_INFINITY;
      float[] bestOnA = null;
      float[] bestOnB = null;
      float bestGapX = 0;
      float bestGapY = 0;
      float bestGapZ = 0;

      for (int sa = 0; sa < segCountA; sa++) {
        float[] A1 = vertsA[sa];
        float[] A2 = vertsA[(sa + 1) % vertsA.length];
        for (int sb = 0; sb < segCountB; sb++) {
          float[] B1 = vertsB[sb];
          float[] B2 = vertsB[(sb + 1) % vertsB.length];

          float[] hit = funcs.closestPoints_segmentXsegment(A1, A2, B1, B2);
          if (hit[6] < best) {
            best = hit[6];
            bestOnA = new float[] { hit[0], hit[1], hit[2] };
            bestOnB = new float[] { hit[3], hit[4], hit[5] };
            bestGapX = hit[7];
            bestGapY = hit[8];
            bestGapZ = hit[9];
          }
        }
      }

      // Decompose the SAME overall-closest 3D point pair found above
      // into its horizontal (XY-plane) and vertical (Z) components -
      // this file's own header comment on why a box/AND test rather
      // than the single combined-distance sphere test this feature
      // originally shipped with. Uses closestPoints_segmentXsegment()'s
      // own gapX/Y/Z (hit[7..9]) directly, rather than resubtracting
      // bestOnA - bestOnB here - that function's own header comment
      // explains why the two are only algebraically equal, not
      // numerically equal: bestOnA/bestOnB are big absolute
      // coordinates, each independently rounded to its own magnitude's
      // float32 ULP, and resubtracting them here would reintroduce
      // exactly the avoidable, origin-distance-dependent error that
      // function's own delta-space gapX/Y/Z was computed specifically
      // to avoid.
      float horizontalGap = sqrt(bestGapX * bestGapX + bestGapY * bestGapY);
      float verticalGap = abs(bestGapZ);
      float requiredHorizontalClearance = effectivePolylineHorizontalClashClearance(pa) + effectivePolylineHorizontalClashClearance(pb);
      float requiredVerticalClearance = effectivePolylineVerticalClashClearance(pa) + effectivePolylineVerticalClashClearance(pb);
      if (horizontalGap < requiredHorizontalClearance && verticalGap < requiredVerticalClearance) {
        ClashDetectionHit h = new ClashDetectionHit();
        h.polylineA = pa;
        h.polylineB = pb;
        h.activityA = actA;
        h.activityB = actB;
        h.overlapStart = overlapStart;
        h.overlapFinish = overlapFinish;
        h.locationOnA = bestOnA;
        h.locationOnB = bestOnB;
        h.horizontalGap = horizontalGap;
        h.verticalGap = verticalGap;
        h.requiredHorizontalClearance = requiredHorizontalClearance;
        h.requiredVerticalClearance = requiredVerticalClearance;
        result.hits.add(h);
      }
    }
  }

  // Worst (smallest gap relative to what's required, on WHICHEVER axis
  // is more violated) first - generalizes the single-distance version's
  // "x.distance - x.requiredClearance" sort key to the two-axis box
  // model by taking the more-negative (more severe) of the two axes'
  // own margins - same "report the most severe thing first" convention
  // this codebase already applies wherever a one-shot sweep like this
  // returns more than one result.
  result.hits.sort((x, y) -> Float.compare(
    max(x.horizontalGap - x.requiredHorizontalClearance, x.verticalGap - x.requiredVerticalClearance),
    max(y.horizontalGap - y.requiredHorizontalClearance, y.verticalGap - y.requiredVerticalClearance)
  ));

  return result;
}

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
// STRAIGHT CONTROL POLYGON, NOT THE TESSELLATED CURVE (settled in
// discussion): a CURVE_SPLINE or isArc Polyline is tested on its raw,
// authored vertices (this.nodes) as straight segments, exactly the same
// basis Polylines.draw()'s own OBJ export already treats as a
// Polyline's "real" geometry for that different purpose. Cheaper, and
// consistent with that existing precedent - but a known, accepted
// tradeoff: right near a curved Polyline's own vertex, this can diverge
// slightly from the true rendered curve, which bulges away from its
// own straight chords.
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
// CLEARANCE: a project-wide default (clashClearanceDefault,
// globalVariables.pde) plus an optional per-Polyline override
// (CLASH_CLEARANCE_KEY below, in that Polyline's own extraParams -
// same opaque-JSON-key mechanism scheduleLinking.pde's own
// ACTIVITY_LINK_KEY already uses, so no new UI is needed for a first
// cut: set one by hand through the Extra Params panel's Bulk Edit/
// Assign Missing tabs, same as an Activity link). A pair's own combined
// clearance is the SUM of each side's own effective clearance (override
// if set, else the project-wide default) - two corridors clash once
// they'd physically overlap, not just once their bare centerlines
// touch.
//
// REPORTING: ONE row per clashing Polyline PAIR, holding the single
// overall minimum distance found across every segment x segment
// combination between them - deliberately not one row per segment
// pair. This is what keeps a shared-or-near-shared vertex from ever
// producing duplicate report rows: several segment pairs around such a
// vertex may all independently compute the very same minimum distance
// (each one correctly clamped to that vertex), but taking a running
// minimum across them just returns that one value once, not a list to
// deduplicate.

// Opaque extraParams key for a Polyline's own clearance override, in
// the same canonical units as clashClearanceDefault (plain meters) -
// see this file's own header comment above for why there's no new,
// dedicated UI for setting it.
final static String CLASH_CLEARANCE_KEY = "clashClearance";

// n's own effective clash clearance: its own CLASH_CLEARANCE_KEY
// override if its extraParams carries one, else the project-wide
// clashClearanceDefault (globalVariables.pde).
float effectivePolylineClashClearance (int n) {
  JSONObject obj = allPolylines.getExtraParamsObject(n);
  if (obj.hasKey(CLASH_CLEARANCE_KEY)) return obj.getFloat(CLASH_CLEARANCE_KEY);
  return clashClearanceDefault;
}

// Number of real, testable straight segments Polyline p actually has -
// n-1 for an open Polyline (getClose()==0), or n (the closing segment
// from the last vertex back to the first included) for a closed one,
// same "close wraps the last segment back to vertex 0" convention
// Polylines.draw() itself already follows. 0 for a degenerate Polyline
// with fewer than 2 vertices (shouldn't normally happen, but defensive
// rather than throwing).
int clashSegmentCountForPolyline (int p) {
  int n = allPolylines.nodes[p].length;
  if (n < 2) return 0;
  return (allPolylines.getClose(p) == 1) ? n : (n - 1);
}

// Segment j's own two endpoints, as {x,y,z} float arrays, for Polyline
// p - j indexes the SEGMENT, not the vertex directly, so segment j runs
// from vertex j to vertex (j+1) mod n (the mod is only ever exercised
// for a closed Polyline's own final, wrap-around segment -
// clashSegmentCountForPolyline() above never returns a count that
// would let an open Polyline's own j reach that wrap).
float[] clashVertexPosition (int p, int j) {
  int vNo = allPolylines.nodes[p][j];
  return new float[] { allPoints.getX(vNo), allPoints.getY(vNo), allPoints.getZ(vNo) };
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
  float[] locationOnA; // {x,y,z} - the point on Polyline A closest to Polyline B, at the pair's own overall minimum
  float[] locationOnB; // {x,y,z} - the mirror point on Polyline B
  float distance; // the pair's own overall minimum distance found
  float requiredClearance; // effectivePolylineClashClearance(A) + effectivePolylineClashClearance(B)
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
// if this ever needs one, not attempted here.
ClashDetectionResult attemptClashDetection () {
  ClashDetectionResult result = new ClashDetectionResult();

  int numPolylines = allPolylines.nodes.length;

  // Every Polyline index that resolves to a live, non-deleted linked
  // Activity (linkedActivityIndexForTarget() - scheduleLinking.pde -
  // already -1-safe for "unlinked" and for a dangling post-purge link)
  // - an unlinked Polyline has no time window of its own and is left
  // out entirely (this file's own header comment on why).
  java.util.ArrayList<Integer> linkedPolylines = new java.util.ArrayList<Integer>();
  int[] linkedActivityOf = new int[numPolylines];
  for (int p = 0; p < numPolylines; p++) {
    int act = linkedActivityIndexForTarget(new ExtraParamsSelectionTarget("polyline", p));
    linkedActivityOf[p] = act;
    if (act >= 0) linkedPolylines.add(p);
  }

  for (int ia = 0; ia < linkedPolylines.size(); ia++) {
    int pa = linkedPolylines.get(ia);
    int actA = linkedActivityOf[pa];
    int segCountA = clashSegmentCountForPolyline(pa);
    if (segCountA == 0) continue; // degenerate Polyline - nothing to test

    for (int ib = ia + 1; ib < linkedPolylines.size(); ib++) {
      int pb = linkedPolylines.get(ib);
      int actB = linkedActivityOf[pb];

      if (actA == actB) continue; // one piece of work, not two trades competing for space - this file's own header comment

      float overlapStart = max(allActivities.getScheduleStart(actA), allActivities.getScheduleStart(actB));
      float overlapFinish = min(allActivities.getScheduleFinish(actA), allActivities.getScheduleFinish(actB));
      if (overlapStart > overlapFinish) continue; // no temporal overlap at all - a normal sequential handoff, not a clash

      int segCountB = clashSegmentCountForPolyline(pb);
      if (segCountB == 0) continue;

      int nA = allPolylines.nodes[pa].length;
      int nB = allPolylines.nodes[pb].length;

      float best = Float.POSITIVE_INFINITY;
      float[] bestOnA = null;
      float[] bestOnB = null;

      for (int sa = 0; sa < segCountA; sa++) {
        float[] A1 = clashVertexPosition(pa, sa);
        float[] A2 = clashVertexPosition(pa, (sa + 1) % nA);
        for (int sb = 0; sb < segCountB; sb++) {
          float[] B1 = clashVertexPosition(pb, sb);
          float[] B2 = clashVertexPosition(pb, (sb + 1) % nB);

          float[] hit = funcs.closestPoints_segmentXsegment(A1, A2, B1, B2);
          if (hit[6] < best) {
            best = hit[6];
            bestOnA = new float[] { hit[0], hit[1], hit[2] };
            bestOnB = new float[] { hit[3], hit[4], hit[5] };
          }
        }
      }

      float requiredClearance = effectivePolylineClashClearance(pa) + effectivePolylineClashClearance(pb);
      if (best < requiredClearance) {
        ClashDetectionHit h = new ClashDetectionHit();
        h.polylineA = pa;
        h.polylineB = pb;
        h.activityA = actA;
        h.activityB = actB;
        h.overlapStart = overlapStart;
        h.overlapFinish = overlapFinish;
        h.locationOnA = bestOnA;
        h.locationOnB = bestOnB;
        h.distance = best;
        h.requiredClearance = requiredClearance;
        result.hits.add(h);
      }
    }
  }

  // Worst (smallest gap relative to what's required) first - same
  // "report the most severe thing first" convention this codebase
  // already applies wherever a one-shot sweep like this returns more
  // than one result.
  result.hits.sort((x, y) -> Float.compare(x.distance - x.requiredClearance, y.distance - y.requiredClearance));

  return result;
}

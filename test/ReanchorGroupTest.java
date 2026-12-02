import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import processing.data.JSONObject;

// __REANCHORGROUP__ (extraCommands.pde, new this session) - re-anchors a
// group tagged by BEGINNEWGROUP's own "geo:1" to the current site
// reference after that reference has moved. Covers: a grounded group's
// pivot and every member category moving uniformly by the same delta
// (including a hand-placed member mixed into an otherwise geo-tagged
// group, and a vertex shared between two members - Polyline/Face's own
// node-index lists both point into the shared allPoints pool, so a
// shared vertex must move exactly once, not twice); an ungrounded group
// (never geo:1-tagged) being left untouched; and the "nothing selected"/
// "site reference hasn't actually moved" no-op branches.
class ReanchorGroupTest {

  private solarchvision_bim app;
  private static final float EPS = 0.01f;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.build_allActions();
    app.locationLongitude = -79.38f;
    app.locationLatitude = 43.65f;
  }

  @Test
  void groundedGroup_movesPivotAndEveryMemberUniformly_includingAHandPlacedOne_andASharedVertexOnlyOnce () {
    float lon0 = -79.37f;
    float lat0 = 43.66f;

    app.runScriptLine("BeginNewGroup x:" + lon0 + " y:" + lat0 + " z:0 geo:1");
    assertEquals(1, app.allGroups.num);

    // Polyline + Face sharing vertex 1 - both nominally "geo-sourced",
    // though REANCHORGROUP can't tell and doesn't try to; this is the
    // dedup case (Select3D.get_Polyline_Vertices()/get_Face_Vertices()'s
    // own "seen" pattern, mirrored for an explicit group range instead
    // of the current selection).
    app.allVertices = new float[][]{{10, 20, 1}, {30, 40, 2}};
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.allFaces.nodes = new int[][]{{1}};
    app.allGroups.setStart_Polyline(0, 0);
    app.allGroups.setStop_Polyline(0, 0);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);

    // A hand-placed Model1D member, never itself created via geo:1 -
    // the "mixed membership" case: it should move with the group all
    // the same, since tracking lives on the group only.
    app.allModel1Ds.create(0, -1, 8, 50, 60, 3, 10, 0, 60, 137.5f, 0.8f, 2.0f, 1.0f, 0.1f);
    app.allGroups.setStart_Model1D(0, 0);
    app.allGroups.setStop_Model1D(0, 0);

    float oldPivotX = app.allGroups.Pivots[0][0];
    float oldPivotY = app.allGroups.Pivots[0][1];

    // The site reference moves.
    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f;

    float[] newPivotXY = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon0, lat0);
    float expectedDx = newPivotXY[0] - oldPivotX;
    float expectedDy = newPivotXY[1] - oldPivotY;
    // A real site-reference move should actually produce a non-trivial
    // delta here - otherwise this test would pass even if the command
    // body silently did nothing.
    assertTrue(Math.abs(expectedDx) > EPS || Math.abs(expectedDy) > EPS);

    app.Select3D.groupSelection = new int[]{0};
    String hint = app.runScriptLine("ReanchorGroup");
    assertEquals("", hint);

    assertEquals(newPivotXY[0], app.allGroups.Pivots[0][0], EPS);
    assertEquals(newPivotXY[1], app.allGroups.Pivots[0][1], EPS);

    assertEquals(10 + expectedDx, app.allVertices[0][0], EPS);
    assertEquals(20 + expectedDy, app.allVertices[0][1], EPS);
    assertEquals(1, app.allVertices[0][2], EPS); // z/elevation untouched

    // Vertex 1 is referenced by both the Polyline and the Face - moved
    // exactly once, not twice.
    assertEquals(30 + expectedDx, app.allVertices[1][0], EPS);
    assertEquals(40 + expectedDy, app.allVertices[1][1], EPS);

    assertEquals(50 + expectedDx, app.allModel1Ds.f_data[0][0], EPS);
    assertEquals(60 + expectedDy, app.allModel1Ds.f_data[0][1], EPS);
    assertEquals(3, app.allModel1Ds.f_data[0][2], EPS); // z untouched
  }

  @Test
  void ungroundedGroup_neverGeoTagged_isLeftUntouched_returnsHint () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0"); // no geo:1 at all
    app.allModel1Ds.create(0, -1, 8, 50, 60, 3, 10, 0, 60, 137.5f, 0.8f, 2.0f, 1.0f, 0.1f);
    app.allGroups.setStart_Model1D(0, 0);
    app.allGroups.setStop_Model1D(0, 0);

    app.locationLongitude = -79.40f; // site reference moves anyway
    app.locationLatitude = 43.70f;

    app.Select3D.groupSelection = new int[]{0};
    String hint = app.runScriptLine("ReanchorGroup");

    assertFalse(hint.isEmpty());
    assertEquals(0, app.allGroups.Pivots[0][0], EPS);
    assertEquals(50, app.allModel1Ds.f_data[0][0], EPS); // never moved
  }

  @Test
  void noGroupSelected_returnsHint_doesNotThrow () {
    String hint = app.runScriptLine("ReanchorGroup");
    assertFalse(hint.isEmpty());
  }

  @Test
  void nonGroupSelection_returnsHint_doesNotThrow () {
    app.allVertices = new float[][]{{0, 0, 0}};
    app.allFaces.nodes = new int[][]{{0}};
    app.Select3D.faceSelection = new int[]{0};

    String hint = app.runScriptLine("ReanchorGroup");
    assertFalse(hint.isEmpty());
  }

  @Test
  void siteReferenceUnchangedSinceCreation_isANoOp_returnsHint () {
    float lon0 = -79.37f;
    float lat0 = 43.66f;
    app.runScriptLine("BeginNewGroup x:" + lon0 + " y:" + lat0 + " z:0 geo:1");

    float pivotXBefore = app.allGroups.Pivots[0][0];

    app.Select3D.groupSelection = new int[]{0};
    String hint = app.runScriptLine("ReanchorGroup"); // locationLongitude/Latitude never moved

    assertFalse(hint.isEmpty());
    assertEquals(pivotXBefore, app.allGroups.Pivots[0][0], EPS);
  }

  // ================= geoOrigin's own "ref" field (geoReferences.pde) ======

  @Test
  void beginNewGroup_geo1_stampsGeoOriginWithTheCurrentRefId () {
    int refBeforeCreation = app.currentGeoRefId(); // nothing's moved yet - id 1

    app.runScriptLine("BeginNewGroup x:-79.37 y:43.66 z:0 geo:1");

    JSONObject obj = app.allGroups.getExtraParamsObject(0);
    assertTrue(obj.hasKey("geoOrigin"));
    JSONObject geoOrigin = obj.getJSONObject("geoOrigin");
    assertTrue(geoOrigin.hasKey("ref"));
    assertEquals(refBeforeCreation, geoOrigin.getInt("ref"));
  }

  @Test
  void reanchorGroup_calledAgainWithNoFurtherMove_isANoOp_secondTime () {
    float lon0 = -79.37f;
    float lat0 = 43.66f;
    app.runScriptLine("BeginNewGroup x:" + lon0 + " y:" + lat0 + " z:0 geo:1");

    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f;

    app.Select3D.groupSelection = new int[]{0};
    String firstHint = app.runScriptLine("ReanchorGroup");
    assertEquals("", firstHint); // the real move - re-anchors

    float pivotXAfterFirst = app.allGroups.Pivots[0][0];
    float pivotYAfterFirst = app.allGroups.Pivots[0][1];

    // Ask again - nothing moved since the first ReanchorGroup call, so
    // this should be the no-op branch (ref already caught up), not a
    // second translation of the group.
    String secondHint = app.runScriptLine("ReanchorGroup");

    assertFalse(secondHint.isEmpty());
    assertEquals(pivotXAfterFirst, app.allGroups.Pivots[0][0], EPS);
    assertEquals(pivotYAfterFirst, app.allGroups.Pivots[0][1], EPS);
  }

  @Test
  void reanchorGroup_siteMovedAwayAndBackToItsOwnOriginalPosition_reusesTheRef_isAPlainNoOp () {
    // The site reference (set in setUp() to -79.38/43.65) is itself a
    // recorded position (id 1) the moment the group below is created
    // under it. Moving away and then back to that exact value reuses
    // id 1 (geoReferences.pde's own whole-history matching) instead of
    // minting a third, distinct id - so by the time ReanchorGroup runs,
    // the group's own stored ref (1) already equals currentGeoRefId()
    // (1) again, and it never even reaches the dx/dy computation: this
    // is the plain "unchanged" branch, the same one
    // siteReferenceUnchangedSinceCreation_isANoOp_returnsHint exercises
    // directly - reuse means a round trip back to a known position
    // never requires a second explicit re-anchor to notice nothing
    // actually needs to move.
    float lon0 = -79.37f;
    float lat0 = 43.66f;
    app.runScriptLine("BeginNewGroup x:" + lon0 + " y:" + lat0 + " z:0 geo:1");

    JSONObject objBefore = app.allGroups.getExtraParamsObject(0);
    int refStampedAtCreation = objBefore.getJSONObject("geoOrigin").getInt("ref");

    float pivotXBefore = app.allGroups.Pivots[0][0];
    float pivotYBefore = app.allGroups.Pivots[0][1];

    app.locationLongitude = -79.40f; // move away
    app.locationLatitude = 43.70f;
    app.locationLongitude = -79.38f; // and back to setUp()'s own original site position
    app.locationLatitude = 43.65f;

    assertEquals(refStampedAtCreation, app.currentGeoRefId(), "sanity check: the move back really did reuse the original id");

    app.Select3D.groupSelection = new int[]{0};
    String hint = app.runScriptLine("ReanchorGroup");

    assertFalse(hint.isEmpty()); // the ordinary "unchanged" hint, not blank
    assertEquals(pivotXBefore, app.allGroups.Pivots[0][0], EPS);
    assertEquals(pivotYBefore, app.allGroups.Pivots[0][1], EPS);
  }
}

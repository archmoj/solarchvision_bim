import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class PolylinesTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= makeEmpty / getters / setters ====================

  @Test
  void makeEmpty_resetsNodesAndOptionsToTheGivenLength () {
    app.allPolylines.makeEmpty(3);
    assertEquals(3, app.allPolylines.nodes.length);
    assertEquals(0, app.allPolylines.nodes[0].length);
    assertEquals(3, app.allPolylines.options.length);
    assertEquals(8, app.allPolylines.options[0].length);
  }

  @Test
  void gettersAndSetters_roundTripEveryOptionColumn () {
    app.allPolylines.makeEmpty(1);
    app.allPolylines.setMaterial(0, 3);
    app.allPolylines.setTessellation(0, 2);
    app.allPolylines.setLayer(0, 5);
    app.allPolylines.setVisibility(0, 1);
    app.allPolylines.setWeight(0, 4);
    app.allPolylines.setClose(0, 1);
    app.allPolylines.setCurveType(0, app.allPolylines.CURVE_SPLINE);
    app.allPolylines.setIsArc(0, 1);
    app.allPolylines.setArcParams(0, new float[]{1, 2, 3, 4, 5, 6, 7});

    assertEquals(3, app.allPolylines.getMaterial(0));
    assertEquals(2, app.allPolylines.getTessellation(0));
    assertEquals(5, app.allPolylines.getLayer(0));
    assertEquals(1, app.allPolylines.getVisibility(0));
    assertEquals(4, app.allPolylines.getWeight(0));
    assertEquals(1, app.allPolylines.getClose(0));
    assertEquals(app.allPolylines.CURVE_SPLINE, app.allPolylines.getCurveType(0));
    assertEquals(1, app.allPolylines.getIsArc(0));
    assertArrayEquals(new float[]{1, 2, 3, 4, 5, 6, 7}, app.allPolylines.getArcParams(0), 0.0001f);
  }

  // ================= create ===========================================

  @Test
  void create_appendsNodesAndOptionsFromTheCurrentGlobalsAndReturnsTheNewIndex () {
    app.current_Material = 3;
    app.current_Tessellation = 2;
    app.current_Layer = 1;
    app.current_Visibility = 1;
    app.current_Weight = 5;
    app.current_Closed = 1;
    app.current_CurveType = app.allPolylines.CURVE_SPLINE;
    app.current_IsArc = 1;
    app.current_ArcParams = new float[]{10, 20, 30, 40, 50, 60, 70};

    int newId = app.allPolylines.create(new int[]{0, 1});

    assertEquals(0, newId);
    assertArrayEquals(new int[]{0, 1}, app.allPolylines.nodes[0]);
    assertArrayEquals(new int[]{3, 2, 1, 1, 5, 1, 1, 1}, app.allPolylines.options[0]);
    assertArrayEquals(new float[]{10, 20, 30, 40, 50, 60, 70}, app.allPolylines.getArcParams(0), 0.0001f);
  }

  @Test
  void create_extendsTheLastGroupsPolylineRangeWhenAGroupExists () {
    app.allGroups.makeEmpty(1);
    app.allGroups.Polylines[0] = new int[]{0, -1};

    app.allPolylines.create(new int[]{0});

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Polylines[0]);
  }

  // ================= beginNewPolyline / add_VertexToLastPolyline ======

  @Test
  void beginNewPolylineThenAddVertex_buildsUpAPolylineIncrementally () {
    app.allVertices = new float[0][3];

    app.allPolylines.beginNewPolyline();
    assertEquals(1, app.allPolylines.nodes.length);
    assertEquals(0, app.allPolylines.nodes[0].length);

    app.allPolylines.add_VertexToLastPolyline(1, 2, 3);
    app.allPolylines.add_VertexToLastPolyline(4, 5, 6);

    assertArrayEquals(new int[]{0, 1}, app.allPolylines.nodes[0]);
    assertEquals(2, app.allVertices.length);
    assertArrayEquals(new float[]{1, 2, 3}, app.allVertices[0], 0.0001f);
  }

  // ================= add_Polyline =====================================

  @Test
  void addPolyline_createsPointsForEveryGivenCoordinateAndOneNewPolyline () {
    app.allVertices = new float[0][3];

    app.allPolylines.add_Polyline(3, 1, 2, 1, 4, 0,
      new float[][]{{0, 0, 0}, {1, 0, 0}, {1, 1, 0}});

    assertEquals(1, app.allPolylines.nodes.length);
    assertArrayEquals(new int[]{0, 1, 2}, app.allPolylines.nodes[0]);
    assertEquals(3, app.allVertices.length);
    assertArrayEquals(new float[]{1, 1, 0}, app.allVertices[2], 0.0001f);
    assertArrayEquals(new int[]{3, 1, 2, 1, 4, 0, 0, 0}, app.allPolylines.options[0]);
    assertEquals(app.allPolylines.CURVE_STRAIGHT, app.allPolylines.getCurveType(0));
    assertEquals(0, app.allPolylines.getIsArc(0));
  }

  // ================= add_Spline =======================================

  @Test
  void addSpline_createsPointsForEveryGivenCoordinateAndMarksTheResultAsACurveSplinePolyline () {
    app.allVertices = new float[0][3];

    app.allPolylines.add_Spline(3, 1, 2, 1, 4, 0,
      new float[][]{{0, 0, 0}, {1, 0, 0}, {1, 1, 0}});

    assertEquals(1, app.allPolylines.nodes.length);
    assertArrayEquals(new int[]{0, 1, 2}, app.allPolylines.nodes[0]);
    assertEquals(3, app.allVertices.length);
    assertArrayEquals(new float[]{1, 1, 0}, app.allVertices[2], 0.0001f);
    assertArrayEquals(new int[]{3, 1, 2, 1, 4, 0, 1, 0}, app.allPolylines.options[0]);
    assertEquals(app.allPolylines.CURVE_SPLINE, app.allPolylines.getCurveType(0));
    assertEquals(0, app.allPolylines.getIsArc(0));
  }

  @Test
  void addSpline_afterAddPolyline_doesNotLeakCurveTypeBetweenTheTwo () {
    // add_Polyline/add_Spline must each pin current_CurveType themselves
    // rather than relying on whatever a previous creation left behind.
    app.allVertices = new float[0][3];

    app.allPolylines.add_Spline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {1, 0, 0}});

    assertEquals(app.allPolylines.CURVE_SPLINE, app.allPolylines.getCurveType(0));
    assertEquals(app.allPolylines.CURVE_STRAIGHT, app.allPolylines.getCurveType(1));
  }

  // ================= add_Arc ==========================================

  @Test
  void addArc_buildsAClosedRegularPolygonApproximatingAFullCircle () {
    app.allVertices = new float[0][3];

    // A full 360deg circle of radius 1 around the origin, in 4 segments.
    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 4, 0, 360);

    assertEquals(4, app.allVertices.length); // the 360deg wraparound point is NOT duplicated
    assertArrayEquals(new float[]{1, 0, 0}, app.allVertices[0], 0.001f);
    assertArrayEquals(new float[]{0, 1, 0}, app.allVertices[1], 0.001f);
    assertArrayEquals(new float[]{-1, 0, 0}, app.allVertices[2], 0.001f);
    assertArrayEquals(new float[]{0, -1, 0}, app.allVertices[3], 0.001f);
    assertEquals(1, app.allPolylines.getClose(0)); // full circles close automatically
    assertEquals(app.allPolylines.CURVE_STRAIGHT, app.allPolylines.getCurveType(0));
    assertEquals(1, app.allPolylines.getIsArc(0));
    assertArrayEquals(new float[]{0, 0, 0, 1, 0, 360, 4}, app.allPolylines.getArcParams(0), 0.0001f);
  }

  @Test
  void addArc_doesNotAutoCloseAPartialArc () {
    app.allVertices = new float[0][3];

    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 2, 0, 180); // a half-circle

    assertEquals(3, app.allVertices.length); // start, midpoint, end - all kept
    assertEquals(0, app.allPolylines.getClose(0));
    assertEquals(1, app.allPolylines.getIsArc(0));
    assertArrayEquals(new float[]{0, 0, 0, 1, 0, 180, 2}, app.allPolylines.getArcParams(0), 0.0001f);
  }

  // The segment count (arcParams[6]) draw() re-tessellates a true circle
  // with has to be stored directly rather than re-derived from vertex
  // count + getClose() - a partial arc can still end up getClose()==1
  // (not just a full circle's own auto-close): __ARC__'s own clz default
  // is 1 regardless of whether ang is a full 360deg sweep (extraCommands.pde),
  // so a caller that leaves clz alone for e.g. a 180deg arc passes clz=1
  // straight through to add_Arc without the 360deg auto-close branch ever
  // firing - meaning this item ends up getClose()==1 with vertex count
  // n+1 (not n), exactly the case a getClose()-based derivation would get
  // wrong.
  @Test
  void addArc_segmentCountIsCorrectEvenWhenClosedButNotAFullCircle () {
    app.allVertices = new float[0][3];

    // clz=1 (as if passed straight through from __ARC__'s own default),
    // TotalAngle=180 (not a multiple of 360, so add_Arc's own auto-close
    // branch does NOT fire and does not touch EndOfLoop).
    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 1, 0, 0, 0, 1, 6, 0, 180);

    assertEquals(7, app.allPolylines.nodes[0].length); // n+1 points for a partial arc, even though...
    assertEquals(1, app.allPolylines.getClose(0));      // ...this is explicitly closed
    assertEquals(1, app.allPolylines.getIsArc(0));
    assertArrayEquals(new float[]{0, 0, 0, 1, 0, 180, 6}, app.allPolylines.getArcParams(0), 0.0001f); // segments=6, not 7
  }

  // ================= intersect =========================================

  @Test
  void intersect_hitsATriangleShapedPolyline () {
    app.allVertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {0, 2, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1, 2}};
    app.allPolylines.options = new int[][]{{0, 0, 0, 1, 0, 0}};

    float[] result = app.allPolylines.intersect(new float[]{0.5f, 0.5f, 10}, new float[]{0, 0, -1});

    assertEquals(0, (int) result[0]);
    assertEquals(0.5f, result[1], 0.0001f);
    assertEquals(0.5f, result[2], 0.0001f);
    assertEquals(10f, result[4], 0.0001f);
  }

  @Test
  void intersect_fansAQuadShapedPolylineAroundItsCentroid () {
    app.allVertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {2, 2, 0}, {0, 2, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1, 2, 3}};
    app.allPolylines.options = new int[][]{{0, 0, 0, 1, 0, 0}};

    float[] result = app.allPolylines.intersect(new float[]{1, 1, 10}, new float[]{0, 0, -1});

    assertEquals(0, (int) result[0]);
    assertEquals(1f, result[1], 0.0001f);
    assertEquals(1f, result[2], 0.0001f);
    assertEquals(10f, result[4], 0.0001f);
  }

  @Test
  void intersect_skipsAnOpenTwoPointPolylineEntirely () {
    // n > 2 is required (a bare line segment has no interior to hit).
    app.allVertices = new float[][]{{0, 0, 0}, {2, 0, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.allPolylines.options = new int[][]{{0, 0, 0, 1, 0, 0}};

    float[] result = app.allPolylines.intersect(new float[]{1, 0, 10}, new float[]{0, 0, -1});

    assertEquals(-1, (int) result[0]);
  }

  @Test
  void intersect_skipsInvisiblePolylines () {
    app.allVertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {0, 2, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1, 2}};
    app.allPolylines.options = new int[][]{{0, 0, 0, 0, 0, 0}}; // visibility=0

    float[] result = app.allPolylines.intersect(new float[]{0.5f, 0.5f, 10}, new float[]{0, 0, -1});

    assertEquals(-1, (int) result[0]);
  }

  // ================= to_XML / from_XML round trip ======================

  @Test
  void toXMLThenFromXML_roundTripsNodesOptionsAndDisplayAll () {
    app.allPolylines.nodes = new int[][]{{5, 6, 7}};
    app.allPolylines.options = new int[][]{{3, 2, 1, 1, 4, 1, 1, 0}};
    app.allPolylines.extraParams = new String[]{"{\"name\":\"fence\"}"};
    app.allPolylines.displayAll = false;

    processing.data.XML root = new processing.data.XML("root");
    app.allPolylines.to_XML(root);

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(1, fresh.nodes.length);
    assertArrayEquals(new int[]{5, 6, 7}, fresh.nodes[0]);
    assertArrayEquals(new int[]{3, 2, 1, 1, 4, 1, 1, 0}, fresh.options[0]);
    assertEquals(app.allPolylines.CURVE_SPLINE, fresh.getCurveType(0));
    assertEquals("{\"name\":\"fence\"}", fresh.getExtraParams(0));
    assertFalse(fresh.displayAll);
  }

  @Test
  void toXMLThenFromXML_roundTripsAnArcsIsArcFlagAndCircleParameters () {
    app.allVertices = new float[0][3];
    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 0, 5, 6, 7, 2, 8, 10, 270);

    processing.data.XML root = new processing.data.XML("root");
    app.allPolylines.to_XML(root);

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(1, fresh.getIsArc(0));
    assertArrayEquals(new float[]{5, 6, 7, 2, 10, 270, 8}, fresh.getArcParams(0), 0.0001f);
  }

  @Test
  void toXMLThenFromXML_doesNotWriteArcParamsForAPlainPolyline () {
    // Confirms from_XML's own isArc==1 guard - a plain polyline never had
    // arcParams populated via create(), so nothing here should attempt to
    // read arcCX/etc. XML attributes that were never written in the
    // first place.
    app.allVertices = new float[0][3];
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {1, 0, 0}});

    processing.data.XML root = new processing.data.XML("root");
    app.allPolylines.to_XML(root);

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(0, fresh.getIsArc(0));
  }

  // ================= extraParams =======================================

  @Test
  void makeEmpty_defaultsExtraParamsToEmptyStringForEveryRow () {
    app.allPolylines.makeEmpty(3);
    assertEquals(3, app.allPolylines.extraParams.length);
    assertEquals("", app.allPolylines.getExtraParams(0));
    assertEquals("", app.allPolylines.getExtraParams(1));
    assertEquals("", app.allPolylines.getExtraParams(2));
  }

  @Test
  void create_defaultsTheNewPolylinesExtraParamsToEmptyString () {
    app.allPolylines.create(new int[]{0, 1, 2});
    assertEquals("", app.allPolylines.getExtraParams(0));
  }

  @Test
  void create_picksUpCurrentExtraParamsWhenACallerHasSetIt () {
    // Mirrors current_Material/current_Tessellation/etc.'s own ambient-
    // global pattern (globalVariables.pde) - a caller sets this
    // immediately before calling create(), the same way it already sets
    // current_Material = m; today.
    app.current_ExtraParams = "{\"globalId\":\"abc123\"}";
    app.allPolylines.create(new int[]{0, 1, 2});
    app.current_ExtraParams = ""; // restore the default for every other test
    assertEquals("{\"globalId\":\"abc123\"}", app.allPolylines.getExtraParams(0));
  }

  @Test
  void getSetExtraParams_roundTripsTheRawString () {
    app.allPolylines.makeEmpty(1);
    app.allPolylines.setExtraParams(0, "{\"name\":\"fence\"}");
    assertEquals("{\"name\":\"fence\"}", app.allPolylines.getExtraParams(0));
  }

  @Test
  void getExtraParamsObject_parsesTheStoredJSON () {
    app.allPolylines.makeEmpty(1);
    app.allPolylines.setExtraParams(0, "{\"name\":\"fence\",\"height\":2}");
    processing.data.JSONObject obj = app.allPolylines.getExtraParamsObject(0);
    assertEquals("fence", obj.getString("name"));
    assertEquals(2, obj.getInt("height"));
  }

  @Test
  void getExtraParamsObject_isAnEmptyObject_whenTheFieldIsEmptyMissingOrBadData () {
    app.allPolylines.makeEmpty(3);
    app.allPolylines.setExtraParams(0, "");
    app.allPolylines.setExtraParams(1, "{}");
    app.allPolylines.setExtraParams(2, "not json");

    assertEquals(0, app.allPolylines.getExtraParamsObject(0).keys().size());
    assertEquals(0, app.allPolylines.getExtraParamsObject(1).keys().size());
    assertEquals(0, app.allPolylines.getExtraParamsObject(2).keys().size());
  }

  @Test
  void setExtraParamsObject_canonicalizesAnEmptyObjectBackToTheEmptyString () {
    app.allPolylines.makeEmpty(1);
    app.allPolylines.setExtraParamsObject(0, new processing.data.JSONObject());
    assertEquals("", app.allPolylines.getExtraParams(0));
  }

  @Test
  void setExtraParamsObject_thenGetExtraParamsObject_roundTrips () {
    app.allPolylines.makeEmpty(1);
    processing.data.JSONObject obj = new processing.data.JSONObject();
    obj.setString("name", "fence");
    obj.setInt("height", 2);
    app.allPolylines.setExtraParamsObject(0, obj);

    processing.data.JSONObject result = app.allPolylines.getExtraParamsObject(0);
    assertEquals("fence", result.getString("name"));
    assertEquals(2, result.getInt("height"));
  }

  @Test
  void fromXML_defaultsExtraParamsToEmptyString_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before extraParams existed at all -
    // no "extraParams" attribute on the <item> element whatsoever, not
    // even an empty one. XML_getString()'s own 3-arg overload
    // (xmlHelpers.pde) is what makes this fall back to "" instead of
    // null.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allPolylines.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("0,1,2");
    child.setInt("material", 0);
    child.setInt("tessellation", 0);
    child.setInt("layer", 0);
    child.setInt("visibility", 1);
    child.setInt("weight", 0);
    child.setInt("close", 0);
    child.setInt("curveType", 0);
    child.setInt("isArc", 0);
    // deliberately no "extraParams" attribute
    parent.setString("displayAll", "true");

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals("", fresh.getExtraParams(0));
  }

  @Test
  void fromXML_defaultsVisibilityToOne_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before visibility existed at all -
    // no "visibility" attribute on the <item> element whatsoever. Before
    // this fix, children[i].getInt("visibility") with no default fell
    // back to XML's own bare default of 0 (hidden) for a missing
    // attribute - now it falls back to 1 (visible), matching the
    // "omitted means visible" convention Solids/Model1Ds/Model2Ds/
    // Cameras/Sections also use.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allPolylines.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("0,1,2");
    child.setInt("material", 0);
    child.setInt("tessellation", 0);
    child.setInt("layer", 0);
    // deliberately no "visibility" attribute
    child.setInt("weight", 0);
    child.setInt("close", 0);
    child.setInt("curveType", 0);
    child.setInt("isArc", 0);
    parent.setString("displayAll", "true");

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(1, fresh.getVisibility(0));
  }

  // ================= tessellatedVertices ==============================
  //
  // Extracted from draw()'s own former inline copy of this exact math
  // (polylines.pde's own comment on tessellatedVertices() explains the
  // refactor) so it's independently testable here instead of only ever
  // being exercisable through a full render. draw() itself is covered
  // separately (no pixel-level test exists or is added here - these
  // tests go after the returned POINTS, the same data draw() now feeds
  // to WIN3D.graphics.vertex() after its own screen-space scale/Y-flip,
  // which these tests deliberately do NOT apply, since this function's
  // own contract is plain model-space).

  @Test
  void tessellatedVertices_openStraightTwoPointPolyline_returnsEndpointsAndMidpoint () {
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}});

    // n==2 forces tessellation=2 (the "so that single line to appear!"
    // special-case) even at the item's own default tessellation level
    // 0 - one segment, 3 samples (q=0,1,2).
    float[][] pts = app.allPolylines.tessellatedVertices(0, 0);

    assertEquals(3, pts.length);
    assertArrayEquals(new float[]{0, 0, 0}, pts[0], 0.0001f);
    assertArrayEquals(new float[]{5, 0, 0}, pts[1], 0.0001f);
    assertArrayEquals(new float[]{10, 0, 0}, pts[2], 0.0001f);
  }

  @Test
  void tessellatedVertices_closedPolyline_includesTheWrapAroundSegment () {
    // A straight-sided "triangle", closed - 3 segments (including the
    // wrap from vertex 2 back to vertex 0), not 2.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 1, new float[][]{{0, 0, 0}, {10, 0, 0}, {0, 10, 0}});
    app.allPolylines.setTessellation(0, 1); // tessellation = 2^1 = 2 (no +2 - not a Spline/Arc)

    float[][] pts = app.allPolylines.tessellatedVertices(0, 0);

    // 3 segments x 3 samples each (q=0..2) = 9, including a duplicate
    // point at every shared vertex (tessellatedVertices()'s own header
    // comment on why that's fine for a segment-distance sweep) - this
    // is itself part of the contract this test is pinning down.
    assertEquals(9, pts.length);
    assertArrayEquals(new float[]{0, 0, 0}, pts[0], 0.0001f); // segment 0 starts at vertex 0
    assertArrayEquals(new float[]{10, 0, 0}, pts[2], 0.0001f); // ...ends at vertex 1
    assertArrayEquals(new float[]{10, 0, 0}, pts[3], 0.0001f); // segment 1 starts at the SAME point (duplicate)
    assertArrayEquals(new float[]{0, 10, 0}, pts[5], 0.0001f); // ...ends at vertex 2
    assertArrayEquals(new float[]{0, 10, 0}, pts[6], 0.0001f); // segment 2 (the wrap) starts at vertex 2
    assertArrayEquals(new float[]{0, 0, 0}, pts[8], 0.0001f); // ...and wraps back to vertex 0 - only a CLOSED Polyline reaches this segment at all
  }

  @Test
  void tessellatedVertices_curveSpline_passesExactlyThroughEverySegmentsOwnTwoVertices () {
    // A bend, not a straight run - the Catmull-Rom curve's own tangents
    // (nonzero here) are irrelevant to this test; this test only pins
    // down the Hermite basis's own h00(0)=1/h01(1)=1 property (every
    // other basis term is 0 at t=0 and t=1), i.e. the curve always
    // passes exactly through its own two control vertices at each
    // segment's own start/end, whatever the tangents do in between.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}, {10, 10, 0}});
    app.allPolylines.setCurveType(0, app.allPolylines.CURVE_SPLINE);
    app.allPolylines.setTessellation(0, 0); // +2 for Spline -> tessellation = 2^2 = 4

    float[][] pts = app.allPolylines.tessellatedVertices(0, 0);

    assertEquals(10, pts.length); // 2 segments x 5 samples each (q=0..4)
    assertArrayEquals(new float[]{0, 0, 0}, pts[0], 0.0001f); // segment 0, q=0 (t=0) - exactly vertex 0
    assertArrayEquals(new float[]{10, 0, 0}, pts[4], 0.0001f); // segment 0, q=4 (t=1) - exactly vertex 1
    assertArrayEquals(new float[]{10, 0, 0}, pts[5], 0.0001f); // segment 1, q=0 (t=0) - exactly vertex 1 again
    assertArrayEquals(new float[]{10, 10, 0}, pts[9], 0.0001f); // segment 1, q=4 (t=1) - exactly vertex 2
  }

  @Test
  void tessellatedVertices_curveSpline_bendsAwayFromTheStraightChordBetweenItsOwnTwoVertices () {
    // Same bend as just above, but this time checking the MIDPOINT (not
    // just the two exactly-matched endpoints) - a real interpolating
    // curve should NOT sit on the plain straight-line midpoint once its
    // own neighbor vertices give it a nonzero tangent.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}, {10, 10, 0}});
    app.allPolylines.setCurveType(0, app.allPolylines.CURVE_SPLINE);
    app.allPolylines.setTessellation(0, 0); // tessellation = 4, so q=2 is the exact segment midpoint (t=0.5)

    float[][] pts = app.allPolylines.tessellatedVertices(0, 0);

    float[] straightMidpoint = {5, 0, 0}; // plain lerp midpoint of segment 0 (vertex 0 -> vertex 1)
    assertTrue(
      app.funcs.vec3_dist(pts[2], straightMidpoint) > 0.5f,
      "a real Catmull-Rom curve should bend measurably away from the straight chord midpoint once it has a nonzero tangent"
    );
  }

  @Test
  void tessellatedVertices_arc_resamplesTheTrueCircleNotJustTheBakedChords () {
    // Same quarter-circle setup as addArc_doesNotAutoCloseAPartialArc()
    // above, but checking the actual curve this time: a true circle of
    // radius 1 around the origin, baked at only 2 segments (so its own
    // polygon chord from vertex 0 {1,0,0} to vertex 1 {0,1,0} badly
    // undershoots the circle at its own midpoint) - re-tessellating at
    // a higher level must recover points genuinely ON the circle
    // (distance 1 from center), not just subdividing that undershooting
    // chord (which would stay at distance ~0.707, same as the chord's
    // own flat midpoint).
    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 2, 0, 180); // a half-circle, 2 segments
    app.allPolylines.setTessellation(0, 0); // +2 for Arc -> tessellation = 4 samples per segment

    float[][] pts = app.allPolylines.tessellatedVertices(0, 0);

    // Segment 0 runs from angle 0 to angle 90 (vertex 0 -> vertex 1) -
    // q=2 (t=0.5) should land at angle 45, i.e. (cos45, sin45, 0),
    // DISTANCE EXACTLY 1 FROM THE ORIGIN - the chord's own flat midpoint
    // would instead be (0.5, 0.5, 0), distance ~0.707.
    float dFromCenter = app.funcs.vec3_dist(pts[2], new float[]{0, 0, 0});
    assertEquals(1f, dFromCenter, 0.001f, "a true-circle resample must stay exactly on the circle, not on the originally-baked chord");
    assertArrayEquals(new float[]{app.funcs.cos_ang(45), app.funcs.sin_ang(45), 0}, pts[2], 0.001f);
  }

  @Test
  void tessellatedVertices_straightPolylineWithBulgeOverride_offsetsAwayFromTheStraightChord () {
    // A bend (not a straight run) with CURVE_STRAIGHT (the default) and
    // isArc==0 - this exercises the OTHER documented use of the same
    // "weight" mechanism this class's own header comment names:
    // "straight segments, optionally bulged by weight". With
    // bulgeWeightOverride==0, segment 0's own midpoint must sit exactly
    // on the straight chord; with a nonzero override, it must not.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}, {10, 10, 0}});
    app.allPolylines.setTessellation(0, 1); // tessellation = 2 (no +2 - CURVE_STRAIGHT, not Arc)

    float[][] noBulge = app.allPolylines.tessellatedVertices(0, 0);
    assertArrayEquals(new float[]{5, 0, 0}, noBulge[1], 0.0001f); // segment 0's own midpoint (q=1 of 2), plain lerp

    float[][] bulged = app.allPolylines.tessellatedVertices(0, 5);
    assertFalse(
      app.funcs.vec3_dist(bulged[1], new float[]{5, 0, 0}) < 0.0001f,
      "a nonzero bulgeWeightOverride must move this sample off the plain straight-line midpoint"
    );
  }

}

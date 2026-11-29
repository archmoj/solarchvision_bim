import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class SolidsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= makeEmpty ========================================

  @Test
  void makeEmpty_resetsDEFToTheGivenLength () {
    app.allSolids.makeEmpty(3);
    assertEquals(3, app.allSolids.DEF.length);
    assertEquals(13, app.allSolids.DEF[0].length);
  }

  // ================= create ===========================================

  @Test
  void create_appendsAllThirteenFieldsAndReturnsTheNewIndex () {
    int newId = app.allSolids.create(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13);

    assertEquals(0, newId);
    assertEquals(1, app.allSolids.DEF.length);
    assertEquals(1f, app.allSolids.get_posX(0), 0.0001f);
    assertEquals(2f, app.allSolids.get_posY(0), 0.0001f);
    assertEquals(3f, app.allSolids.get_posZ(0), 0.0001f);
    assertEquals(4f, app.allSolids.get_powX(0), 0.0001f);
    assertEquals(5f, app.allSolids.get_powY(0), 0.0001f);
    assertEquals(6f, app.allSolids.get_powZ(0), 0.0001f);
    assertEquals(7f, app.allSolids.get_scaleX(0), 0.0001f);
    assertEquals(8f, app.allSolids.get_scaleY(0), 0.0001f);
    assertEquals(9f, app.allSolids.get_scaleZ(0), 0.0001f);
    assertEquals(10f, app.allSolids.get_rotX(0), 0.0001f);
    assertEquals(11f, app.allSolids.get_rotY(0), 0.0001f);
    assertEquals(12f, app.allSolids.get_rotZ(0), 0.0001f);
    assertEquals(13f, app.allSolids.get_value(0), 0.0001f);
  }

  @Test
  void create_extendsTheLastGroupsSolidRangeWhenAGroupExists () {
    app.allGroups.makeEmpty(1);
    app.allGroups.Solids[0] = new int[]{0, -1};

    app.allSolids.create(0, 0, 0, 2, 2, 2, 1, 1, 1, 0, 0, 0, 0);

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Solids[0]);
  }

  // ================= setters (getters already exercised above) ========

  @Test
  void settersAndGetters_roundTripEveryColumn () {
    app.allSolids.DEF = new float[][]{new float[13]};

    app.allSolids.set_posX(0, 1);
    app.allSolids.set_posY(0, 2);
    app.allSolids.set_posZ(0, 3);
    app.allSolids.set_powX(0, 4);
    app.allSolids.set_powY(0, 5);
    app.allSolids.set_powZ(0, 6);
    app.allSolids.set_scaleX(0, 7);
    app.allSolids.set_scaleY(0, 8);
    app.allSolids.set_scaleZ(0, 9);
    app.allSolids.set_rotX(0, 10);
    app.allSolids.set_rotY(0, 11);
    app.allSolids.set_rotZ(0, 12);
    app.allSolids.set_value(0, 13);

    assertEquals(1f, app.allSolids.get_posX(0), 0.0001f);
    assertEquals(13f, app.allSolids.get_value(0), 0.0001f);
  }

  // ================= updatePosition / updatePowers / Scale / RotateXYZ =

  @Test
  void updatePosition_overwritesAllThreePositionColumns () {
    app.allSolids.DEF = new float[][]{{9, 9, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}};
    app.allSolids.updatePosition(0, 1, 2, 3);
    assertEquals(1f, app.allSolids.get_posX(0), 0.0001f);
    assertEquals(2f, app.allSolids.get_posY(0), 0.0001f);
    assertEquals(3f, app.allSolids.get_posZ(0), 0.0001f);
  }

  @Test
  void updatePowers_overwritesAllThreePowerColumns () {
    app.allSolids.DEF = new float[][]{{0, 0, 0, 9, 9, 9, 0, 0, 0, 0, 0, 0, 0}};
    app.allSolids.updatePowers(0, 1, 2, 3);
    assertEquals(1f, app.allSolids.get_powX(0), 0.0001f);
    assertEquals(2f, app.allSolids.get_powY(0), 0.0001f);
    assertEquals(3f, app.allSolids.get_powZ(0), 0.0001f);
  }

  @Test
  void scale_multipliesTheExistingScaleRatherThanReplacingIt () {
    app.allSolids.DEF = new float[][]{{0, 0, 0, 0, 0, 0, 2, 2, 2, 0, 0, 0, 0}};
    app.allSolids.Scale(0, 2, 3, 4);
    assertEquals(4f, app.allSolids.get_scaleX(0), 0.0001f);
    assertEquals(6f, app.allSolids.get_scaleY(0), 0.0001f);
    assertEquals(8f, app.allSolids.get_scaleZ(0), 0.0001f);
  }

  @Test
  void rotateXYZ_addsToTheExistingRotationRatherThanReplacingIt () {
    app.allSolids.DEF = new float[][]{{0, 0, 0, 0, 0, 0, 0, 0, 0, 10, 20, 30, 0}};
    app.allSolids.RotateX(0, 5);
    app.allSolids.RotateY(0, 5);
    app.allSolids.RotateZ(0, 5);
    assertEquals(15f, app.allSolids.get_rotX(0), 0.0001f);
    assertEquals(25f, app.allSolids.get_rotY(0), 0.0001f);
    assertEquals(35f, app.allSolids.get_rotZ(0), 0.0001f);
  }

  // ================= get_Distance ======================================

  @Test
  void getDistance_isOneExactlyOnTheSurfaceOfAUnitSphere () {
    // powX=powY=powZ=2, scale=1,1,1, no rotation: a standard Euclidean
    // unit sphere. A point exactly 1 unit from the center should read
    // distance 1.0; a point at the center reads 0; twice the radius
    // reads 2.0 - a clean, verifiable sanity check for this formula.
    app.allSolids.DEF = new float[][]{{0, 0, 0, 2, 2, 2, 1, 1, 1, 0, 0, 0, 0}};

    assertEquals(1f, app.allSolids.get_Distance(0, 1, 0, 0), 0.001f);
    assertEquals(0f, app.allSolids.get_Distance(0, 0, 0, 0), 0.001f);
    assertEquals(2f, app.allSolids.get_Distance(0, 2, 0, 0), 0.001f);
  }

  // ================= intersect =========================================

  @Test
  void intersect_hitsAQuadUsingTheAngleSumPointInPolygonTest () {
    app.allSolids.Vertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {2, 2, 0}, {0, 2, 0}};
    app.allSolids.Faces = new int[][]{{0, 1, 2, 3}};
    app.allSolids.num_visualFaces = 1; // so OBJ_ID = f directly

    float[] result = app.allSolids.intersect(new float[]{1, 1, 10}, new float[]{0, 0, -1});

    assertEquals(0, (int) result[0]);
    assertEquals(1f, result[1], 0.0001f);
    assertEquals(1f, result[2], 0.0001f);
    assertEquals(0f, result[3], 0.0001f);
    assertEquals(10f, result[4], 0.0001f);
  }

  @Test
  void intersect_missesWhenThePlaneIsHitButThePointFallsOutsideTheQuad () {
    // Distinct from the other intersect()s' geometric-miss case: this
    // ray still hits the INFINITE plane (dist2intersect > 0 either way,
    // since the quad is flat), but the angle-sum at that point comes out
    // well under 360deg, correctly rejecting it - verified independently
    // in Python before writing this assertion.
    app.allSolids.Vertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {2, 2, 0}, {0, 2, 0}};
    app.allSolids.Faces = new int[][]{{0, 1, 2, 3}};
    app.allSolids.num_visualFaces = 1;

    float[] result = app.allSolids.intersect(new float[]{50, 50, 10}, new float[]{0, 0, -1});

    assertEquals(-1, (int) result[0]);
  }

  // ================= to_XML / from_XML round trip ======================

  @Test
  void toXMLThenFromXML_roundTripsEveryFieldIncludingValue () {
    app.allSolids.DEF = new float[][]{{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 99}};
    app.allSolids.extraParams = new String[]{"{\"material\":\"concrete\"}"};
    app.allSolids.displayAll = false;
    app.allSolids.colorScaleIndex = 5;
    app.allSolids.colorScaleDirection = -1;
    app.allSolids.colorScaleFactor = 0.75f;

    processing.data.XML root = new processing.data.XML("root");
    app.allSolids.to_XML(root);

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(1, fresh.DEF.length);
    assertEquals(1f, fresh.get_posX(0), 0.0001f);
    assertEquals(12f, fresh.get_rotZ(0), 0.0001f);
    assertEquals(99f, fresh.get_value(0), 0.0001f); // now correctly restored
    assertEquals("{\"material\":\"concrete\"}", fresh.getExtraParams(0));

    assertFalse(fresh.displayAll);
    assertEquals(5, fresh.colorScaleIndex);
    assertEquals(-1, fresh.colorScaleDirection);
    assertEquals(0.75f, fresh.colorScaleFactor, 0.0001f);
  }

  // ================= extraParams ======================================

  @Test
  void makeEmpty_setsExtraParamsToEmptyStringsForEveryEntry () {
    app.allSolids.makeEmpty(3);
    assertEquals(3, app.allSolids.extraParams.length);
    assertEquals("", app.allSolids.getExtraParams(0));
    assertEquals("", app.allSolids.getExtraParams(1));
    assertEquals("", app.allSolids.getExtraParams(2));
  }

  @Test
  void create_defaultsTheNewSolidsExtraParamsToEmptyString () {
    int newId = app.allSolids.create(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13);
    assertEquals("", app.allSolids.getExtraParams(newId));
  }

  @Test
  void create_withExplicitExtraParams_setsItDirectlyInsteadOfDefaultingToEmptyString () {
    int newId = app.allSolids.create(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, "{\"material\":\"concrete\"}");
    assertEquals("{\"material\":\"concrete\"}", app.allSolids.getExtraParams(newId));
  }

  @Test
  void getExtraParams_isDefensiveForNullOrOutOfRangeIndex () {
    assertEquals("", app.allSolids.getExtraParams(0));

    app.allSolids.makeEmpty(2);
    assertEquals("", app.allSolids.getExtraParams(-1));
    assertEquals("", app.allSolids.getExtraParams(5));
  }

  @Test
  void setExtraParamsThenGetExtraParams_roundTripsTheRawString () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setExtraParams(0, "{\"material\":\"steel\"}");
    assertEquals("{\"material\":\"steel\"}", app.allSolids.getExtraParams(0));
  }

  @Test
  void ensureExtraParamsLength_padsShortArrayWithEmptyStringsAndPreservesExisting () {
    app.allSolids.DEF = new float[][]{{0,0,0,0,0,0,0,0,0,0,0,0,0}, {0,0,0,0,0,0,0,0,0,0,0,0,0}};
    app.allSolids.extraParams = new String[]{"{\"a\":1}"};

    app.allSolids.ensureExtraParamsLength();

    assertEquals(2, app.allSolids.extraParams.length);
    assertEquals("{\"a\":1}", app.allSolids.getExtraParams(0));
    assertEquals("", app.allSolids.getExtraParams(1));
  }

  @Test
  void ensureExtraParamsLength_isANoOpWhenAlreadyTheRightLength () {
    app.allSolids.makeEmpty(2);
    app.allSolids.setExtraParams(0, "{\"a\":1}");
    app.allSolids.ensureExtraParamsLength();
    assertEquals("{\"a\":1}", app.allSolids.getExtraParams(0));
    assertEquals(2, app.allSolids.extraParams.length);
  }

  @Test
  void getExtraParamsObject_parsesValidJSONIntoAJSONObject () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setExtraParams(0, "{\"material\":\"glass\",\"count\":3}");

    processing.data.JSONObject obj = app.allSolids.getExtraParamsObject(0);

    assertEquals("glass", obj.getString("material"));
    assertEquals(3, obj.getInt("count"));
  }

  @Test
  void getExtraParamsObject_collapsesEmptyOrMissingOrBadDataToAnEmptyObject () {
    app.allSolids.makeEmpty(3);
    app.allSolids.setExtraParams(1, null);
    app.allSolids.setExtraParams(2, "not valid json");

    assertEquals(0, app.allSolids.getExtraParamsObject(0).keys().size());
    assertEquals(0, app.allSolids.getExtraParamsObject(1).keys().size());
    assertEquals(0, app.allSolids.getExtraParamsObject(2).keys().size());
  }

  @Test
  void setExtraParamsObject_canonicalizesAnEmptyObjectBackToEmptyString () {
    app.allSolids.makeEmpty(1);
    processing.data.JSONObject empty = new processing.data.JSONObject();
    app.allSolids.setExtraParamsObject(0, empty);
    assertEquals("", app.allSolids.getExtraParams(0));
  }

  @Test
  void setExtraParamsObjectThenGetExtraParamsObject_roundTripsViaJSON () {
    app.allSolids.makeEmpty(1);
    processing.data.JSONObject obj = new processing.data.JSONObject();
    obj.setString("material", "wood");
    obj.setInt("count", 7);

    app.allSolids.setExtraParamsObject(0, obj);
    processing.data.JSONObject fresh = app.allSolids.getExtraParamsObject(0);

    assertEquals("wood", fresh.getString("material"));
    assertEquals(7, fresh.getInt("count"));
  }

  @Test
  void fromXML_defaultsExtraParamsToEmptyString_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before extraParams existed at all - no
    // "extraParams" attribute on the <item> element whatsoever, not even
    // an empty one. XML_getString()'s own 3-arg overload (xmlHelpers.pde)
    // is what makes this fall back to "" instead of null.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allSolids.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("1,2,3,4,5,6,7,8,9,10,11,12,99");
    // deliberately no "extraParams" attribute
    parent.setString("displayAll", "true");

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(1, fresh.DEF.length);
    assertEquals("", fresh.getExtraParams(0));
  }

  // ================= visibility ========================================

  @Test
  void makeEmpty_defaultsVisibilityToOneForEveryEntry () {
    app.allSolids.makeEmpty(3);
    assertEquals(3, app.allSolids.visibility.length);
    assertEquals(1, app.allSolids.getVisibility(0));
    assertEquals(1, app.allSolids.getVisibility(1));
    assertEquals(1, app.allSolids.getVisibility(2));
  }

  @Test
  void setVisibilityThenGetVisibility_roundTripsTheValue () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setVisibility(0, 0);
    assertEquals(0, app.allSolids.getVisibility(0));
  }

  @Test
  void getVisibility_isDefensiveForOutOfRangeIndexAndDefaultsToVisible () {
    app.allSolids.makeEmpty(2);
    assertEquals(1, app.allSolids.getVisibility(-1));
    assertEquals(1, app.allSolids.getVisibility(5));
  }

  @Test
  void ensureVisibilityLength_padsShortArrayWithOnesAndPreservesExisting () {
    app.allSolids.DEF = new float[][]{{0,0,0,0,0,0,0,0,0,0,0,0,0}, {0,0,0,0,0,0,0,0,0,0,0,0,0}};
    app.allSolids.visibility = new int[]{0};

    app.allSolids.ensureVisibilityLength();

    assertEquals(2, app.allSolids.visibility.length);
    assertEquals(0, app.allSolids.getVisibility(0));
    assertEquals(1, app.allSolids.getVisibility(1));
  }

  @Test
  void toXMLThenFromXML_roundTripsVisibility () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setVisibility(0, 0);

    processing.data.XML root = new processing.data.XML("root");
    app.allSolids.to_XML(root);

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(0, fresh.getVisibility(0));
  }

  @Test
  void fromXML_defaultsVisibilityToOne_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before visibility existed on this
    // class at all - no "visibility" attribute on the <item> element
    // whatsoever. The 2-arg children[i].getInt("visibility", 1) call in
    // from_XML is what makes this fall back to 1 (visible) instead of
    // XML's own bare default of 0 (hidden).
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allSolids.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("1,2,3,4,5,6,7,8,9,10,11,12,99");
    // deliberately no "visibility" attribute
    parent.setString("displayAll", "true");

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(1, fresh.DEF.length);
    assertEquals(1, fresh.getVisibility(0));
  }

  // ================= phaseRatio ========================================

  @Test
  void makeEmpty_defaultsPhaseRatioToOneForEveryEntry () {
    app.allSolids.makeEmpty(3);
    assertEquals(3, app.allSolids.phaseRatio.length);
    assertEquals(1, app.allSolids.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allSolids.getPhaseRatio(1), 0.0001f);
    assertEquals(1, app.allSolids.getPhaseRatio(2), 0.0001f);
  }

  @Test
  void setPhaseRatioThenGetPhaseRatio_roundTripsTheValue () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setPhaseRatio(0, 0.42f);
    assertEquals(0.42f, app.allSolids.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void setPhaseRatio_clampsAboveOneAndBelowZero () {
    app.allSolids.makeEmpty(1);

    app.allSolids.setPhaseRatio(0, 1.5f);
    assertEquals(1, app.allSolids.getPhaseRatio(0), 0.0001f);

    app.allSolids.setPhaseRatio(0, -0.5f);
    assertEquals(0, app.allSolids.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void getPhaseRatio_isDefensiveForOutOfRangeIndexAndDefaultsToOne () {
    app.allSolids.makeEmpty(2);
    assertEquals(1, app.allSolids.getPhaseRatio(-1), 0.0001f);
    assertEquals(1, app.allSolids.getPhaseRatio(5), 0.0001f);
  }

  @Test
  void ensurePhaseRatioLength_padsShortArrayWithOnesAndPreservesExisting () {
    app.allSolids.DEF = new float[][]{{0,0,0,0,0,0,0,0,0,0,0,0,0}, {0,0,0,0,0,0,0,0,0,0,0,0,0}};
    app.allSolids.phaseRatio = new float[]{0.3f};

    app.allSolids.ensurePhaseRatioLength();

    assertEquals(2, app.allSolids.phaseRatio.length);
    assertEquals(0.3f, app.allSolids.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allSolids.getPhaseRatio(1), 0.0001f);
  }

  @Test
  void toXMLThenFromXML_roundTripsPhaseRatio () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setPhaseRatio(0, 0.65f);

    processing.data.XML root = new processing.data.XML("root");
    app.allSolids.to_XML(root);

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(0.65f, fresh.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void fromXML_defaultsPhaseRatioToOne_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before phaseRatio existed on this
    // class at all - no "phaseRatio" attribute on the <item> element
    // whatsoever.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allSolids.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("1,2,3,4,5,6,7,8,9,10,11,12,99");
    // deliberately no "phaseRatio" attribute
    parent.setString("displayAll", "true");

    solarchvision_bim.Solids fresh = app.new Solids();
    fresh.from_XML(root);

    assertEquals(1, fresh.getPhaseRatio(0), 0.0001f);
  }

  // ================= phaseRatioScaledLinearFactor ========================
  // draw()'s own per-axis scale multiplier - pulled out into its own
  // pure method (see test/README.md's "Extending this" section) since
  // draw() itself isn't unit-testable here, needing a real
  // WIN3D.graphics context.

  @Test
  void phaseRatioScaledLinearFactor_atPhaseRatioOne_isOne () {
    app.allSolids.makeEmpty(1);
    assertEquals(1, app.allSolids.getPhaseRatio(0), 0.0001f); // default
    assertEquals(1f, app.allSolids.phaseRatioScaledLinearFactor(0), 0.0001f);
  }

  @Test
  void phaseRatioScaledLinearFactor_atZero_isZero () {
    app.allSolids.makeEmpty(1);
    app.allSolids.setPhaseRatio(0, 0f);
    assertEquals(0f, app.allSolids.phaseRatioScaledLinearFactor(0), 0.0001f);
  }

  @Test
  void phaseRatioScaledLinearFactor_cubedBackOut_reproducesPhaseRatio () {
    // The whole point of the cube root: applying this factor on all 3
    // axes scales volume by phaseRatio itself, not phaseRatio^3 - so
    // cubing the factor back out should land on the original phaseRatio,
    // for any value in 0..1, not just 0.5.
    app.allSolids.makeEmpty(1);

    app.allSolids.setPhaseRatio(0, 0.5f);
    float factorHalf = app.allSolids.phaseRatioScaledLinearFactor(0);
    assertEquals(0.5f, factorHalf * factorHalf * factorHalf, 0.0001f);

    app.allSolids.setPhaseRatio(0, 0.125f);
    float factorEighth = app.allSolids.phaseRatioScaledLinearFactor(0);
    assertEquals(0.5f, factorEighth, 0.0001f); // cbrt(0.125) == 0.5 exactly
    assertEquals(0.125f, factorEighth * factorEighth * factorEighth, 0.0001f);
  }
}

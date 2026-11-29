import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class Model1DsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= makeEmpty ========================================

  @Test
  void makeEmpty_resetsFDataAndIDataToTheGivenLength () {
    app.allModel1Ds.makeEmpty(3);
    assertEquals(3, app.allModel1Ds.num);
    assertEquals(3, app.allModel1Ds.f_data.length);
    assertEquals(11, app.allModel1Ds.f_data[0].length);
    assertEquals(3, app.allModel1Ds.i_data.length);
    assertEquals(3, app.allModel1Ds.i_data[0].length);
  }

  // ================= create ===========================================

  @Test
  void create_appendsFDataAndIDataAndIncrementsNum () {
    app.allModel1Ds.create(7, 99, 5, 10, 20, 30, 2, 45, 1, 2, 3, 4, 5, 6);

    assertEquals(1, app.allModel1Ds.num);
    assertEquals(10f, app.allModel1Ds.getX(0), 0.0001f);
    assertEquals(20f, app.allModel1Ds.getY(0), 0.0001f);
    assertEquals(30f, app.allModel1Ds.getZ(0), 0.0001f);
    assertEquals(2f, app.allModel1Ds.getScale(0), 0.0001f);
    assertEquals(45f, app.allModel1Ds.getRotation(0), 0.0001f);
    assertEquals(1f, app.allModel1Ds.getBranchTilt(0), 0.0001f);
    assertEquals(2f, app.allModel1Ds.getBranchTwist(0), 0.0001f);
    assertEquals(3f, app.allModel1Ds.getBranchRatio(0), 0.0001f);
    assertEquals(4f, app.allModel1Ds.getTreeBase(0), 0.0001f);
    assertEquals(5f, app.allModel1Ds.getTrunkSize(0), 0.0001f);
    assertEquals(6f, app.allModel1Ds.getLeafSize(0), 0.0001f);
    assertEquals(7, app.allModel1Ds.getType(0));
    assertEquals(99, app.allModel1Ds.getSeed(0));
    assertEquals(5, app.allModel1Ds.getDegreeMax(0));
  }

  @Test
  void create_extendsTheLastGroupsModel1DRangeWhenAGroupExists () {
    app.allGroups.makeEmpty(1);
    app.allGroups.Model1Ds[0] = new int[]{0, -1};

    app.allModel1Ds.create(0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Model1Ds[0]);
  }

  // ================= setters (the other half of the getter round trip) =

  @Test
  void settersAndGetters_roundTripEveryColumn () {
    app.allModel1Ds.f_data = new float[][]{new float[11]};
    app.allModel1Ds.i_data = new int[][]{new int[3]};

    app.allModel1Ds.setX(0, 1);
    app.allModel1Ds.setY(0, 2);
    app.allModel1Ds.setZ(0, 3);
    app.allModel1Ds.setScale(0, 4);
    app.allModel1Ds.setRotation(0, 5);
    app.allModel1Ds.setBranchTilt(0, 6);
    app.allModel1Ds.setBranchTwist(0, 7);
    app.allModel1Ds.setBranchRatio(0, 8);
    app.allModel1Ds.setTreeBase(0, 9);
    app.allModel1Ds.setTrunkSize(0, 10);
    app.allModel1Ds.setLeafSize(0, 11);
    app.allModel1Ds.setType(0, 1);
    app.allModel1Ds.setSeed(0, 2);
    app.allModel1Ds.setDegreeMax(0, 3);

    assertEquals(1f, app.allModel1Ds.getX(0), 0.0001f);
    assertEquals(11f, app.allModel1Ds.getLeafSize(0), 0.0001f);
    assertEquals(1, app.allModel1Ds.getType(0));
    assertEquals(2, app.allModel1Ds.getSeed(0));
    assertEquals(3, app.allModel1Ds.getDegreeMax(0));
  }

  // ================= move / magS ======================================

  @Test
  void move_addsTheOffsetToPositionOnly () {
    app.allModel1Ds.f_data = new float[][]{{1, 1, 1, 5, 0, 0, 0, 0, 0, 0, 0}};
    app.allModel1Ds.move(0, 1, 2, 3);
    assertEquals(2f, app.allModel1Ds.getX(0), 0.0001f);
    assertEquals(3f, app.allModel1Ds.getY(0), 0.0001f);
    assertEquals(4f, app.allModel1Ds.getZ(0), 0.0001f);
    assertEquals(5f, app.allModel1Ds.getScale(0), 0.0001f); // untouched
  }

  @Test
  void magS_multipliesScaleOnly () {
    app.allModel1Ds.f_data = new float[][]{{1, 1, 1, 5, 0, 0, 0, 0, 0, 0, 0}};
    app.allModel1Ds.magS(0, 3);
    assertEquals(15f, app.allModel1Ds.getScale(0), 0.0001f);
    assertEquals(1f, app.allModel1Ds.getX(0), 0.0001f); // untouched
  }

  // ================= intersect =========================================

  @Test
  void intersect_hitsAQuadThroughItsCentroid () {
    app.allModel1Ds.Vertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {2, 2, 0}, {0, 2, 0}};
    app.allModel1Ds.Faces = new int[][]{{0, 1, 2, 3}};

    float[] result = app.allModel1Ds.intersect(new float[]{1, 1, 10}, new float[]{0, 0, -1});

    assertEquals(0, (int) result[0]);
    assertEquals(1f, result[1], 0.0001f);
    assertEquals(1f, result[2], 0.0001f);
    assertEquals(0f, result[3], 0.0001f);
    assertEquals(10f, result[4], 0.0001f);
  }

  @Test
  void intersect_returnsMinusOneWhenNothingIsHit () {
    app.allModel1Ds.Vertices = new float[][]{{0, 0, 0}, {2, 0, 0}, {2, 2, 0}, {0, 2, 0}};
    app.allModel1Ds.Faces = new int[][]{{0, 1, 2, 3}};

    // Aimed well outside the quad.
    float[] result = app.allModel1Ds.intersect(new float[]{50, 50, 10}, new float[]{0, 0, -1});

    assertEquals(-1, (int) result[0]);
  }

  // ================= to_XML / from_XML round trip ======================

  @Test
  void toXMLThenFromXML_roundTripsEveryColumn () {
    app.allModel1Ds.f_data = new float[][]{{10, 20, 30, 2, 45, 1, 2, 3, 4, 5, 6}};
    app.allModel1Ds.i_data = new int[][]{{7, 99, 5}};
    app.allModel1Ds.extraParams = new String[]{"{\"species\":\"oak\"}"};
    app.allModel1Ds.num = 1;
    app.allModel1Ds.displayAll = false;
    app.allModel1Ds.displayLeaves = false;

    processing.data.XML root = new processing.data.XML("root");
    app.allModel1Ds.to_XML(root);

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals(1, fresh.num);
    assertEquals(10f, fresh.getX(0), 0.0001f);
    assertEquals(45f, fresh.getRotation(0), 0.0001f);
    assertEquals(6f, fresh.getLeafSize(0), 0.0001f);
    assertEquals(7, fresh.getType(0));
    assertEquals(99, fresh.getSeed(0));
    assertEquals(5, fresh.getDegreeMax(0));
    assertEquals("{\"species\":\"oak\"}", fresh.getExtraParams(0));
    assertFalse(fresh.displayAll);
    assertFalse(fresh.displayLeaves);
  }

  // ================= extraParams =======================================

  @Test
  void makeEmpty_defaultsExtraParamsToEmptyStringForEveryRow () {
    app.allModel1Ds.makeEmpty(3);
    assertEquals(3, app.allModel1Ds.extraParams.length);
    assertEquals("", app.allModel1Ds.getExtraParams(0));
    assertEquals("", app.allModel1Ds.getExtraParams(1));
    assertEquals("", app.allModel1Ds.getExtraParams(2));
  }

  @Test
  void create_defaultsTheNewTreesExtraParamsToEmptyString () {
    app.allModel1Ds.create(0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    assertEquals("", app.allModel1Ds.getExtraParams(0));
  }

  @Test
  void create_withExplicitExtraParams_setsItDirectlyInsteadOfDefaultingToEmptyString () {
    app.allModel1Ds.create(0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, "{\"species\":\"oak\"}");
    assertEquals(1, app.allModel1Ds.num);
    assertEquals("{\"species\":\"oak\"}", app.allModel1Ds.getExtraParams(0));
  }

  @Test
  void getSetExtraParams_roundTripsTheRawString () {
    app.allModel1Ds.makeEmpty(1);
    app.allModel1Ds.setExtraParams(0, "{\"species\":\"oak\"}");
    assertEquals("{\"species\":\"oak\"}", app.allModel1Ds.getExtraParams(0));
  }

  @Test
  void getExtraParamsObject_parsesTheStoredJSON () {
    app.allModel1Ds.makeEmpty(1);
    app.allModel1Ds.setExtraParams(0, "{\"species\":\"oak\",\"age\":5}");
    processing.data.JSONObject obj = app.allModel1Ds.getExtraParamsObject(0);
    assertEquals("oak", obj.getString("species"));
    assertEquals(5, obj.getInt("age"));
  }

  @Test
  void getExtraParamsObject_isAnEmptyObject_whenTheFieldIsEmptyMissingOrBadData () {
    app.allModel1Ds.makeEmpty(3);
    app.allModel1Ds.setExtraParams(0, "");
    app.allModel1Ds.setExtraParams(1, "{}");
    app.allModel1Ds.setExtraParams(2, "not json");

    assertEquals(0, app.allModel1Ds.getExtraParamsObject(0).keys().size());
    assertEquals(0, app.allModel1Ds.getExtraParamsObject(1).keys().size());
    assertEquals(0, app.allModel1Ds.getExtraParamsObject(2).keys().size());
  }

  @Test
  void setExtraParamsObject_canonicalizesAnEmptyObjectBackToTheEmptyString () {
    app.allModel1Ds.makeEmpty(1);
    app.allModel1Ds.setExtraParamsObject(0, new processing.data.JSONObject());
    assertEquals("", app.allModel1Ds.getExtraParams(0));
  }

  @Test
  void setExtraParamsObject_thenGetExtraParamsObject_roundTrips () {
    app.allModel1Ds.makeEmpty(1);
    processing.data.JSONObject obj = new processing.data.JSONObject();
    obj.setString("species", "oak");
    obj.setInt("age", 5);
    app.allModel1Ds.setExtraParamsObject(0, obj);

    processing.data.JSONObject result = app.allModel1Ds.getExtraParamsObject(0);
    assertEquals("oak", result.getString("species"));
    assertEquals(5, result.getInt("age"));
  }

  @Test
  void fromXML_defaultsExtraParamsToEmptyString_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before extraParams existed at all -
    // no "extraParams" attribute on the <item> element whatsoever, not
    // even an empty one. XML_getString()'s own 3-arg overload
    // (xmlHelpers.pde) is what makes this fall back to "" instead of
    // null.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allModel1Ds.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setInt("type", 0);
    child.setInt("seed", 0);
    child.setInt("degreeMax", 0);
    // deliberately no "extraParams" attribute
    child.setContent("10,20,30,2,45,1,2,3,4,5,6");
    parent.setString("displayAll", "true");
    parent.setString("displayLeaves", "true");

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals("", fresh.getExtraParams(0));
  }

  @Test
  void cloneModel1D_inheritsExtraParamsFromTheSourceTree () {
    app.allModel1Ds.f_data = new float[][]{new float[11]};
    app.allModel1Ds.i_data = new int[][]{new int[3]};
    app.allModel1Ds.extraParams = new String[]{"{\"species\":\"oak\"}"};
    app.allModel1Ds.num = 1;

    app.Clone3D.cloneModel1D(0, true, false);

    assertEquals(2, app.allModel1Ds.num);
    assertEquals("{\"species\":\"oak\"}", app.allModel1Ds.getExtraParams(1));
  }

  // ================= visibility ========================================

  @Test
  void makeEmpty_defaultsVisibilityToOneForEveryEntry () {
    app.allModel1Ds.makeEmpty(3);
    assertEquals(3, app.allModel1Ds.visibility.length);
    assertEquals(1, app.allModel1Ds.getVisibility(0));
    assertEquals(1, app.allModel1Ds.getVisibility(1));
    assertEquals(1, app.allModel1Ds.getVisibility(2));
  }

  @Test
  void setVisibilityThenGetVisibility_roundTripsTheValue () {
    app.allModel1Ds.makeEmpty(1);
    app.allModel1Ds.setVisibility(0, 0);
    assertEquals(0, app.allModel1Ds.getVisibility(0));
  }

  @Test
  void getVisibility_isDefensiveForOutOfRangeIndexAndDefaultsToVisible () {
    app.allModel1Ds.makeEmpty(2);
    assertEquals(1, app.allModel1Ds.getVisibility(-1));
    assertEquals(1, app.allModel1Ds.getVisibility(5));
  }

  @Test
  void ensureVisibilityLength_padsShortArrayWithOnesAndPreservesExisting () {
    app.allModel1Ds.f_data = new float[][]{new float[11], new float[11]};
    app.allModel1Ds.visibility = new int[]{0};

    app.allModel1Ds.ensureVisibilityLength();

    assertEquals(2, app.allModel1Ds.visibility.length);
    assertEquals(0, app.allModel1Ds.getVisibility(0));
    assertEquals(1, app.allModel1Ds.getVisibility(1));
  }

  @Test
  void toXMLThenFromXML_roundTripsVisibility () {
    app.allModel1Ds.f_data = new float[][]{{10, 20, 30, 2, 45, 1, 2, 3, 4, 5, 6}};
    app.allModel1Ds.i_data = new int[][]{{7, 99, 5}};
    app.allModel1Ds.extraParams = new String[]{""};
    app.allModel1Ds.visibility = new int[]{0};
    app.allModel1Ds.num = 1;

    processing.data.XML root = new processing.data.XML("root");
    app.allModel1Ds.to_XML(root);

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals(0, fresh.getVisibility(0));
  }

  @Test
  void fromXML_defaultsVisibilityToOne_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before visibility existed on this
    // class at all - no "visibility" attribute on the <item> element
    // whatsoever.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allModel1Ds.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setInt("type", 0);
    child.setInt("seed", 0);
    child.setInt("degreeMax", 0);
    // deliberately no "visibility" attribute
    child.setContent("10,20,30,2,45,1,2,3,4,5,6");
    parent.setString("displayAll", "true");
    parent.setString("displayLeaves", "true");

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals(1, fresh.getVisibility(0));
  }

  // ================= phaseRatio ========================================

  @Test
  void makeEmpty_defaultsPhaseRatioToOneForEveryEntry () {
    app.allModel1Ds.makeEmpty(3);
    assertEquals(3, app.allModel1Ds.phaseRatio.length);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(1), 0.0001f);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(2), 0.0001f);
  }

  @Test
  void setPhaseRatioThenGetPhaseRatio_roundTripsTheValue () {
    app.allModel1Ds.makeEmpty(1);
    app.allModel1Ds.setPhaseRatio(0, 0.42f);
    assertEquals(0.42f, app.allModel1Ds.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void setPhaseRatio_clampsAboveOneAndBelowZero () {
    app.allModel1Ds.makeEmpty(1);

    app.allModel1Ds.setPhaseRatio(0, 1.5f);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(0), 0.0001f);

    app.allModel1Ds.setPhaseRatio(0, -0.5f);
    assertEquals(0, app.allModel1Ds.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void getPhaseRatio_isDefensiveForOutOfRangeIndexAndDefaultsToOne () {
    app.allModel1Ds.makeEmpty(2);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(-1), 0.0001f);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(5), 0.0001f);
  }

  @Test
  void ensurePhaseRatioLength_padsShortArrayWithOnesAndPreservesExisting () {
    app.allModel1Ds.f_data = new float[][]{new float[11], new float[11]};
    app.allModel1Ds.phaseRatio = new float[]{0.3f};

    app.allModel1Ds.ensurePhaseRatioLength();

    assertEquals(2, app.allModel1Ds.phaseRatio.length);
    assertEquals(0.3f, app.allModel1Ds.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(1), 0.0001f);
  }

  @Test
  void toXMLThenFromXML_roundTripsPhaseRatio () {
    app.allModel1Ds.f_data = new float[][]{{10, 20, 30, 2, 45, 1, 2, 3, 4, 5, 6}};
    app.allModel1Ds.i_data = new int[][]{{7, 99, 5}};
    app.allModel1Ds.extraParams = new String[]{""};
    app.allModel1Ds.phaseRatio = new float[]{0.65f};
    app.allModel1Ds.num = 1;

    processing.data.XML root = new processing.data.XML("root");
    app.allModel1Ds.to_XML(root);

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals(0.65f, fresh.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void fromXML_defaultsPhaseRatioToOne_whenTheAttributeIsMissingEntirely () {
    // Simulates a save file written before phaseRatio existed on this
    // class at all - no "phaseRatio" attribute on the <item> element
    // whatsoever.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allModel1Ds.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setInt("type", 0);
    child.setInt("seed", 0);
    child.setInt("degreeMax", 0);
    // deliberately no "phaseRatio" attribute
    child.setContent("10,20,30,2,45,1,2,3,4,5,6");
    parent.setString("displayAll", "true");
    parent.setString("displayLeaves", "true");

    solarchvision_bim.Model1Ds fresh = app.new Model1Ds();
    fresh.from_XML(root);

    assertEquals(1, fresh.getPhaseRatio(0), 0.0001f);
  }

  // ================= phaseRatioScaledRadius ============================
  // draw()'s/build_win3DCache()'s own "rad" - pulled out into its own
  // pure method (see test/README.md's "Extending this" section) since
  // neither of those is unit-testable here, both needing a real
  // WIN3D.graphics context.

  @Test
  void phaseRatioScaledRadius_atPhaseRatioOne_matchesScaleTimesPointTwoFive () {
    app.allModel1Ds.create(0, 0, 5, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0);
    assertEquals(1, app.allModel1Ds.getPhaseRatio(0), 0.0001f); // default
    assertEquals(0.5f, app.allModel1Ds.phaseRatioScaledRadius(0), 0.0001f); // 2 * 1 * 0.25
  }

  @Test
  void phaseRatioScaledRadius_atHalf_isHalfOfTheFullRadius () {
    app.allModel1Ds.create(0, 0, 5, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0);
    app.allModel1Ds.setPhaseRatio(0, 0.5f);
    assertEquals(0.25f, app.allModel1Ds.phaseRatioScaledRadius(0), 0.0001f); // 2 * 0.5 * 0.25
  }

  @Test
  void phaseRatioScaledRadius_atZero_isZeroRegardlessOfScale () {
    app.allModel1Ds.create(0, 0, 5, 0, 0, 0, 100, 0, 0, 0, 0, 0, 0, 0);
    app.allModel1Ds.setPhaseRatio(0, 0f);
    assertEquals(0f, app.allModel1Ds.phaseRatioScaledRadius(0), 0.0001f);
  }

  // ================= applySeedVariant =================================
  // Seed (getSeed()/setSeed()) used to be inert - randomSeed(seed) was
  // called right before every recursive branch walk, but nothing
  // downstream ever called random() (makeBranch()/cacheBranch() are
  // fully deterministic), so two trees with identical explicit fields
  // always came out as exact clones regardless of Seed. applySeedVariant()
  // is what fixes that: called once per tree, right after
  // branchTilt/branchTwist/branchRatio are set from that tree's own
  // getters (draw()'s own immediate-render branch and
  // build_win3DCache(), the only two places that do either), nudging
  // those three fields by a seeded-random amount so same explicit
  // fields + different Seed now visibly differ.

  @Test
  void applySeedVariant_sameSeedAlwaysProducesTheSameNudge () {
    app.allModel1Ds.branchTilt = 10;
    app.allModel1Ds.branchTwist = 20;
    app.allModel1Ds.branchRatio = 0.5f;
    app.allModel1Ds.applySeedVariant(42);
    float tilt1 = app.allModel1Ds.branchTilt;
    float twist1 = app.allModel1Ds.branchTwist;
    float ratio1 = app.allModel1Ds.branchRatio;

    app.allModel1Ds.branchTilt = 10;
    app.allModel1Ds.branchTwist = 20;
    app.allModel1Ds.branchRatio = 0.5f;
    app.allModel1Ds.applySeedVariant(42);

    assertEquals(tilt1, app.allModel1Ds.branchTilt, 0.0001f);
    assertEquals(twist1, app.allModel1Ds.branchTwist, 0.0001f);
    assertEquals(ratio1, app.allModel1Ds.branchRatio, 0.0001f);
  }

  @Test
  void applySeedVariant_differentSeedsProduceDifferentNudges () {
    app.allModel1Ds.branchTilt = 10;
    app.allModel1Ds.branchTwist = 20;
    app.allModel1Ds.branchRatio = 0.5f;
    app.allModel1Ds.applySeedVariant(1);
    float tilt1 = app.allModel1Ds.branchTilt;

    app.allModel1Ds.branchTilt = 10;
    app.allModel1Ds.branchTwist = 20;
    app.allModel1Ds.branchRatio = 0.5f;
    app.allModel1Ds.applySeedVariant(2);
    float tilt2 = app.allModel1Ds.branchTilt;

    assertNotEquals(tilt1, tilt2, 0.0001f);
  }

  @Test
  void applySeedVariant_keepsNudgesSmallRelativeToTheFieldsOwnModifySelectedRange () {
    // Branch Tilt/Twist's own Modify Selected range is 0-360 degrees
    // (uiRollout.pde) - the nudge should be a small variation around
    // the user's own explicit value, not swamp it.
    app.allModel1Ds.branchTilt = 100;
    app.allModel1Ds.branchTwist = 100;
    app.allModel1Ds.branchRatio = 0.5f;
    app.allModel1Ds.applySeedVariant(7);

    assertTrue(Math.abs(app.allModel1Ds.branchTilt - 100) <= 8.0001f);
    assertTrue(Math.abs(app.allModel1Ds.branchTwist - 100) <= 8.0001f);
  }

  @Test
  void applySeedVariant_clampsBranchRatioToItsOwnValidRange_evenAtTheLowEdge () {
    // Branch Ratio's own Modify Selected range is 0.05-1 (uiRollout.pde)
    // - starting right at the bottom edge and rolling a negative nudge
    // must not push it to 0 or below, which makeBranch()'s own
    // recursive w*branchRatio/h*branchRatio scaling has no defense
    // against.
    app.allModel1Ds.branchTilt = 0;
    app.allModel1Ds.branchTwist = 0;
    app.allModel1Ds.branchRatio = 0.05f;

    for (int seed = 0; seed < 50; seed++) {
      app.allModel1Ds.branchRatio = 0.05f;
      app.allModel1Ds.applySeedVariant(seed);
      assertTrue(app.allModel1Ds.branchRatio >= 0.05f, "seed " + seed + " produced " + app.allModel1Ds.branchRatio);
      assertTrue(app.allModel1Ds.branchRatio <= 1f, "seed " + seed + " produced " + app.allModel1Ds.branchRatio);
    }
  }
}

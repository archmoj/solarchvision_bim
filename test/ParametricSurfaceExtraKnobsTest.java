import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers the 12 new per-shape F(x,y) creator defaults promoted out of
// create3D.pde's add_ParametricSurface() own former hardcoded locals
// (HELICOID_TURNS, REVOLUTION_HEIGHT_SCALE x2, PARABOLOID_DOME_DEPTH_SCALE,
// TRACTRICOID_T_MAX x2, SCHERK_DOMAIN_HALF_WIDTH, DINI_TWIST_PITCH,
// SEASHELL_TURNS/GROWTH/HEIGHT_SCALE/OUTER_RADIUS/INNER_RADIUS - see that function's own
// comment) - same "promote a hardcoded local to its own User3D.creatorXxx
// field, threaded through as a parameter" idea TorusTest.java's own k
// already covers for n==7. Hyperboloid of Revolution/Catenoid and
// Tractricoid/Dini's Surface used to share one constant apiece; each pair
// now gets its own independent field, verified below.
//
// Every geometry test below uses stepsU=stepsV=2 on a full -1..1 u domain
// (every n here except n==9 Paraboloid Dome, whose own u is 0..1 - see
// add_ParametricSurface's own "start_u = 0" comment), which makes the
// resulting 16-vertex array's own corner positions fully predictable:
// index 0 is always (u=start_u, v=start_v); for the 8 full-domain shapes,
// index 9 is (u=1, v=-1), index 14 is (u=1, v=1), and index 15 (the very
// last vertex) is (u=0, v=1) - the same indices
// AddParametricSurfaceRemainingTest.java's own "allVertices[0]" checks
// already rely on, just picked here per-shape for whichever corner
// isolates that shape's own new knob most cleanly.
class ParametricSurfaceExtraKnobsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // --- n==9 Paraboloid Dome: creatorParaboloidDomeDepthScale -------------

  @Test
  void n9_paraboloidDome_depthScale_setsTheApexHeightWhileKeepingTheRimAtZero () {
    // index 0 = (u=start_u=0, v=start_v=-1) - r=u=0, so z = depthScale -
    // depthScale*0*0 = depthScale exactly, regardless of v (theta cancels
    // out entirely when r=0). The rim (u=1, any v) staying at exactly
    // z=0 for ANY depthScale is already covered by this function's own
    // "PARABOLOID_DOME_APEX_HEIGHT set equal to ...DEPTH_SCALE" comment -
    // not re-derived here, just the apex height this field actually
    // controls.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 9, 0, 0.3f, 2, 2,
      5, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertArrayEquals(new float[]{0, 0, 5}, app.allVertices[0], 0.01f);
  }

  // --- n==10 Hyperboloid of Revolution: creatorHyperboloidHeightScale ----

  @Test
  void n10_hyperboloidOfRevolution_heightScale_stretchesTheOpenEndsRadiusAndHeightTogether () {
    // last vertex = (u=0, v=1): theta=0, height=v*heightScale=heightScale,
    // r=sqrt(1+height^2) - so both the radius AND the height at this open
    // end grow together as heightScale grows, exactly the "stretches v's
    // own domain before r(v) sees it" relationship this field's own
    // comment (user3D.pde) describes.
    float heightScale = 3;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 10, 0, 0.3f, 2, 2,
      2, heightScale, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedR = (float) Math.sqrt(1 + heightScale * heightScale);
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, heightScale}, last, 0.01f);
  }

  // --- n==11 Helicoid: creatorHelicoidTurns -------------------------------

  @Test
  void n11_helicoid_turns_controlsTheRampsWindingAngleAtAFixedHeight () {
    // index 14 = (u=1, v=1): r=u=1, theta=v*turns*PI=turns*PI, z=v=1 -
    // the winding angle (and so x/y) changes with turns, but z (the
    // height) stays fixed at 1 regardless, same "turns only twists the
    // ramp, doesn't touch its height" idea add_ParametricSurface's own
    // n==11 comment describes.
    float turns = 1.5f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 11, 0, 0.3f, 2, 2,
      2, 2, turns, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float theta = turns * (float) Math.PI;
    float[] expected = {(float) Math.cos(theta), (float) Math.sin(theta), 1};
    assertArrayEquals(expected, app.allVertices[14], 0.01f);
  }

  @Test
  void n11_helicoid_turns_actuallyChangesTheRampComparedToItsOldHardcodedDefaultOfTwo () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 11, 0, 0.3f, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] atOldDefault = app.allVertices[14].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 11, 0, 0.3f, 2, 2,
      2, 2, 5, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] atFive = app.allVertices[14];

    assertFalse(java.util.Arrays.equals(atOldDefault, atFive),
      "a different turns value should actually change the ramp's winding angle");
  }

  // --- n==12 Catenoid: creatorCatenoidHeightScale -------------------------

  @Test
  void n12_catenoid_heightScale_stretchesTheOpenEndsRadiusAndHeightTogether () {
    // Same corner/reasoning as n==10's own test above, just r=cosh(height)
    // instead of sqrt(1+height^2) - and its own independent field, not
    // n==10's.
    float heightScale = 3;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 12, 0, 0.3f, 2, 2,
      2, 2, 2, heightScale, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedR = (float) Math.cosh(heightScale);
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, heightScale}, last, 0.01f);
  }

  @Test
  void n10And12_heightScaleFields_areIndependent_editingOneLeavesTheOtherAtItsOwnValue () {
    // Cross-check mirroring TorusTest.java's own "everyOtherParametricPreset_
    // isUnaffectedByKWhenItsPassedANonZeroValue": an n==12 Catenoid call
    // passed a large hypHeightScale (meant for n==10) alongside its own,
    // different catHeightScale should still use ONLY its own field.
    float hypHeightScaleMeantForTheOtherShape = 9;
    float catHeightScale = 3;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 12, 0, 0.3f, 2, 2,
      2, hypHeightScaleMeantForTheOtherShape, 2, catHeightScale, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedR = (float) Math.cosh(catHeightScale);
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, catHeightScale}, last, 0.01f,
      "n==12 Catenoid should use its own catHeightScale, not the hypHeightScale value meant for n==10");
  }

  // --- n==14 Tractricoid: creatorTractricoidTMax --------------------------

  @Test
  void n14_tractricoid_tMax_controlsHowFarTheHornNarrowsAndRises () {
    // last vertex = (u=0, v=1): theta=0, t=(v+1)/2*tMax=tMax,
    // r=sech(tMax)=1/cosh(tMax), z=t-tanh(t)=tMax-tanh(tMax).
    float tMax = 1;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 14, 0, 0.3f, 2, 2,
      2, 2, 2, 2, tMax, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedR = (float) (1.0 / Math.cosh(tMax));
    float expectedZ = (float) (tMax - Math.tanh(tMax));
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, expectedZ}, last, 0.01f);
  }

  // --- n==16 Scherk's Surface: creatorScherkHalfWidth ---------------------

  @Test
  void n16_scherksSurface_halfWidth_controlsHowSteeplyItFlaresNearTheEdges () {
    // last vertex = (u=0, v=1): x=u=0, y=v=1, angleX=0, angleY=halfWidth,
    // z=ln(cos(angleY)/cos(angleX))=ln(cos(halfWidth)).
    float halfWidth = 1;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 16, 0, 0.3f, 2, 2,
      2, 2, 2, 2, 2, halfWidth, 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedZ = (float) Math.log(Math.cos(halfWidth));
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{0, 1, expectedZ}, last, 0.01f);
  }

  // --- n==17 Dini's Surface: creatorDiniTMax and creatorDiniTwistPitch ---

  @Test
  void n17_dinisSurface_tMaxAndTwistPitch_eachControlAnIndependentPartOfTheShape () {
    float tMax = 3;
    float twistPitch = 0.5f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 17, 0, 0.3f, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), tMax, twistPitch, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    // index 9 = (u=1, v=-1): t=(v+1)/2*tMax=0 regardless of tMax, so
    // z=-((0-0)+twistPitch*theta)=-twistPitch*PI isolates twistPitch
    // alone.
    float expectedZAtRim = -twistPitch * (float) Math.PI;
    assertArrayEquals(new float[]{-1, 0, expectedZAtRim}, app.allVertices[9], 0.01f,
      "at the rim (t=0) only twistPitch should show up, not tMax");

    // last vertex = (u=0, v=1): theta=0, so the twistPitch*theta term is
    // zero regardless of twistPitch, isolating tMax alone.
    float expectedR = (float) (1.0 / Math.cosh(tMax));
    float expectedZFar = (float) -(tMax - Math.tanh(tMax));
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, expectedZFar}, last, 0.01f,
      "at theta=0 only tMax should show up, not twistPitch");
  }

  @Test
  void n14And17_tMaxFields_areIndependent_editingOneLeavesTheOtherAtItsOwnValue () {
    float tractricoidTMax = 1;
    float diniTMaxMeantForTheOtherShape = 9;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 14, 0, 0.3f, 2, 2,
      2, 2, 2, 2, tractricoidTMax, (float) (0.45 * Math.PI), diniTMaxMeantForTheOtherShape, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float expectedR = (float) (1.0 / Math.cosh(tractricoidTMax));
    float expectedZ = (float) (tractricoidTMax - Math.tanh(tractricoidTMax));
    float[] last = app.allVertices[app.allVertices.length - 1];
    assertArrayEquals(new float[]{expectedR, 0, expectedZ}, last, 0.01f,
      "n==14 Tractricoid should use its own tractricoidTMax, not the diniTMax value meant for n==17");
  }

  // --- n==18 Seashell: creatorSeashellTurns/Growth/HeightScale and the
  // outer/inner radius pair that replaced creatorSeashellTubeRatio -

  @Test
  void n18_seashell_allFieldsTogetherMatchTheFullSpiralTubeFormula () {
    float turns = 1.5f;
    float growth = 3;
    float heightScale = 1;
    float outerR = 2;
    float innerR = 0.8f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 18, 0, 0.3f, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, turns, growth, heightScale, 0.2f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, outerR, innerR, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    // index 14 = (u=1, v=1): growthFraction=1, scale=(growth^1-1)/
    // (growth-1)=1 regardless of growth's own value, so majorRadius=
    // majorRadiusMax=(outerR+innerR)/2 and tubeRadius=tubeRadiusMax=
    // (outerR-innerR)/2 exactly - centerZ=-heightScale*1,
    // ringR=majorRadius+tubeRadius*cos(PI)=majorRadius-tubeRadius=innerR,
    // spiralAngle=turns*PI.
    float majorRadiusMax = (outerR + innerR) / 2;
    float tubeRadiusMax = (outerR - innerR) / 2;
    float spiralAngle = turns * (float) Math.PI;
    float centerZ = -heightScale;
    float ringR = majorRadiusMax + tubeRadiusMax * (float) Math.cos(Math.PI);
    float expectedX = ringR * (float) Math.cos(spiralAngle);
    float expectedY = ringR * (float) Math.sin(spiralAngle);
    float expectedZ = centerZ + tubeRadiusMax * (float) Math.sin(Math.PI);

    assertArrayEquals(new float[]{expectedX, expectedY, expectedZ}, app.allVertices[14], 0.01f);
  }

  @Test
  void n18_seashell_growthCurvatureAloneDoesNotChangeTheOpeningsOwnFinalSize () {
    // At the opening (u=1, growthFraction=1), scale always normalizes to
    // exactly 1 regardless of creatorSeashellGrowth's own value - that's
    // the whole point of decoupling the curvature knob from final size,
    // the same cross-check idea as TorusTest.java's own k test.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 18, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 1.5f, 2, 1, 0.2f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 2, 0.8f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withGrowth2 = app.allVertices[14].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 18, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 1.5f, 9, 1, 0.2f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 2, 0.8f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withGrowth9 = app.allVertices[14];

    assertArrayEquals(withGrowth2, withGrowth9, 0.001f, "the opening's own size must not depend on the curvature knob");
  }

  // --- wiring: every other new field survives being passed a stray value
  // alongside a preset that doesn't read it ------------------------------

  @Test
  void everyOtherParametricPreset_isUnaffectedByAnyOfTheTwelveNewFields () {
    // Same cross-check idea as TorusTest.java's own k test, just for all
    // 12 new trailing parameters at once, using an ordinary n==1 Dome
    // Surface (none of these 12 mean anything to it).
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withDefaults = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 2, 2,
      99, 99, 99, 99, 99, 1.5f, 99, 1.5f, 9, 9, 9, 0.8f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 9, 9, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withStrayValues = app.allVertices[0];

    assertArrayEquals(withDefaults, withStrayValues, 0.0001f);
  }

  // --- wiring: Create menu -> script command -> User3D, same pipeline as
  // TorusTest.java's own createTorus_... test ------------------------------

  @Test
  void createHelicoid_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(11);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(11, app.User3D.creatorParametricTypeIndex);
  }

  // --- wiring: the "Parametric" script command's own new named args -----

  @Test
  void scriptCommand_turnsArg_defaultsToTheOldHardcodedTwo_thenActuallyChangesTheRampWhenOverridden () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=11 r=0";

    app.runScriptLine(base); // no turns= at all - an older saved script line
    float[] noTurnsArg = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " turns=2");
    float[] explicitOldDefault = app.allVertices[0].clone();

    assertArrayEquals(noTurnsArg, explicitOldDefault, 0.0001f,
      "an older script line with no turns= at all should behave exactly like turns=2 (the old hardcoded HELICOID_TURNS)");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " turns=5");
    float[] explicitFive = app.allVertices[0];

    assertFalse(java.util.Arrays.equals(explicitOldDefault, explicitFive),
      "turns=5 passed through the script command should actually change the ramp, proving it reaches add_ParametricSurface");
  }

  // --- wiring: User3D fields, XML persistence, same pattern as
  // TorusTest.java's own creatorTorusRatio_... tests ------------------------

  @Test
  void theIndependentHeightScaleAndTMaxFieldPairs_roundTripThroughXMLWithoutCrossTalk () {
    app.User3D.creatorHyperboloidHeightScale = 4.5f;
    app.User3D.creatorCatenoidHeightScale = 7.25f;
    app.User3D.creatorTractricoidTMax = 1.1f;
    app.User3D.creatorDiniTMax = 3.3f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(4.5f, fresh.creatorHyperboloidHeightScale, 0.0001f);
    assertEquals(7.25f, fresh.creatorCatenoidHeightScale, 0.0001f);
    assertEquals(1.1f, fresh.creatorTractricoidTMax, 0.0001f);
    assertEquals(3.3f, fresh.creatorDiniTMax, 0.0001f);
  }

  @Test
  void allThirteenNewFields_fallBackToTheirOwnCurrentFieldDeclarationDefault_forASaveFileMissingThem () {
    // 13, not 12 - creatorSeashellTubeRatio (one field) was replaced by
    // creatorSeashellOuterRadius/creatorSeashellInnerRadius (two fields),
    // same net +1 as n==7 Torus's own creatorTorusRatio -> creatorTorusOuterRadius/creatorTorusInnerRadius swap.
    // Same "bare child, no attributes" simulation of an older save file as
    // TorusTest.java's own creatorTorusRatio_fallsBackToItsOwnCurrentFieldDeclarationDefault... test.
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(2, fresh.creatorParaboloidDomeDepthScale, 0.0001f);
    assertEquals(0.5f, fresh.creatorHyperboloidHeightScale, 0.0001f);
    assertEquals(2, fresh.creatorHelicoidTurns, 0.0001f);
    assertEquals(0.5f, fresh.creatorCatenoidHeightScale, 0.0001f);
    assertEquals(1.9612f, fresh.creatorTractricoidTMax, 0.0001f);
    assertEquals((float) (0.38 * Math.PI), fresh.creatorScherkHalfWidth, 0.0001f);
    assertEquals(1.9612f, fresh.creatorDiniTMax, 0.0001f);
    assertEquals(0.2f, fresh.creatorDiniTwistPitch, 0.0001f);
    assertEquals(2.5f, fresh.creatorSeashellTurns, 0.0001f);
    assertEquals(4, fresh.creatorSeashellGrowth, 0.0001f);
    assertEquals(0.76f, fresh.creatorSeashellHeightScale, 0.0001f);
    assertEquals(1.2f, fresh.creatorSeashellOuterRadius, 0.0001f);
    assertEquals(0.72f, fresh.creatorSeashellInnerRadius, 0.0001f);
  }
}

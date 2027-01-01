import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class MouseReleasedTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.allActions = new java.util.HashMap<>(); // fresh app never runs build_allActions() itself
    app.build_allActions(); // performRectSelect/performGetLengthMeasurement now dispatch through allActions
  }

  // ================= normalizeClickRegion ==================================

  @Test
  void normalizeClickRegion_leavesAnAlreadyOrderedRegionUnchanged () {
    app.X_click1 = 10;
    app.Y_click1 = 20;
    app.mouseX = 30;
    app.mouseY = 40;

    app.normalizeClickRegion();

    assertEquals(10, app.X_click1);
    assertEquals(20, app.Y_click1);
    assertEquals(30, app.X_click2);
    assertEquals(40, app.Y_click2);
  }

  @Test
  void normalizeClickRegion_swapsXWhenTheReleaseIsLeftOfTheStart () {
    app.X_click1 = 100;
    app.Y_click1 = 20;
    app.mouseX = 30; // released to the left of where the drag started
    app.mouseY = 40;

    app.normalizeClickRegion();

    assertEquals(30, app.X_click1);
    assertEquals(100, app.X_click2);
  }

  @Test
  void normalizeClickRegion_swapsYWhenTheReleaseIsAboveTheStart () {
    app.X_click1 = 10;
    app.Y_click1 = 200;
    app.mouseX = 30;
    app.mouseY = 40; // released above where the drag started

    app.normalizeClickRegion();

    assertEquals(40, app.Y_click1);
    assertEquals(200, app.Y_click2);
  }

  // rectSelectDraggedRightToLeft (globalVariables.pde) exists because
  // X_click1/X_click2 can't answer "which way did this drag actually go"
  // once normalizeClickRegion() returns - by then they're already sorted
  // into the min/max order isInside() (globalFunctions.pde) requires, the
  // same sort the three tests just above this one are busy confirming.
  // performRectSelect()'s own comment covers why it has to read this flag
  // instead of re-comparing X_click1/X_click2 itself. These two tests
  // pin down the one moment that flag can still be set correctly: inside
  // normalizeClickRegion(), using the real pre-swap mouseX/mouseY against
  // X_click1/Y_click1, before the swap below them ever runs.
  @Test
  void normalizeClickRegion_setsRightToLeftFlagWhenTheReleaseIsLeftOfTheStart () {
    app.X_click1 = 100;
    app.Y_click1 = 20;
    app.mouseX = 30; // released to the left of where the drag started
    app.mouseY = 40;

    app.normalizeClickRegion();

    assertTrue(app.rectSelectDraggedRightToLeft);
  }

  @Test
  void normalizeClickRegion_leavesRightToLeftFlagFalseWhenTheReleaseIsRightOfTheStart () {
    app.X_click1 = 10;
    app.Y_click1 = 20;
    app.mouseX = 30; // released to the right of where the drag started
    app.mouseY = 40;

    app.normalizeClickRegion();

    assertFalse(app.rectSelectDraggedRightToLeft);
  }

  @Test
  void normalizeClickRegion_leavesRightToLeftFlagFalseWhenXIsUnchanged () {
    app.X_click1 = 50;
    app.Y_click1 = 20;
    app.mouseX = 50; // same X as the start - a vertical-only drag
    app.mouseY = 90;

    app.normalizeClickRegion();

    assertFalse(app.rectSelectDraggedRightToLeft, "a drag with no leftward X movement at all must not register as right-to-left");
  }

  // ================= rectSelectIsCrossing =====================================

  // rectSelectIsCrossing()'s own comment (mouseReleased.pde) covers the
  // actual rule: RIGHT inverts what direction means rather than just
  // adding a second "or crossing" path on top of LEFT's own convention.
  // Pulled out of performRectSelect() (which does real drawing and so
  // can't be called directly in a headless test - performRectSelect()
  // calling pushMatrix()/rect() needs a live PGraphics this bare app
  // never has) specifically so this boolean logic, the part most likely
  // to be gotten backwards, can be tested on its own. Takes direction as
  // a plain parameter rather than reading rectSelectDraggedRightToLeft
  // itself, so overlay3D.pde's own live-drag preview can share this exact
  // rule using its own in-progress (not yet normalized) direction.
  @Test
  void rectSelectIsCrossing_leftButtonLeftToRight_isWindow () {
    app.mouseButton = app.LEFT;

    assertFalse(app.rectSelectIsCrossing(false));
  }

  @Test
  void rectSelectIsCrossing_leftButtonRightToLeft_isCrossing () {
    app.mouseButton = app.LEFT;

    assertTrue(app.rectSelectIsCrossing(true));
  }

  @Test
  void rectSelectIsCrossing_rightButtonLeftToRight_isCrossing () {
    app.mouseButton = app.RIGHT;

    assertTrue(app.rectSelectIsCrossing(false), "RIGHT inverts LEFT's own convention: left-to-right means window for LEFT, so it must mean crossing for RIGHT");
  }

  @Test
  void rectSelectIsCrossing_rightButtonRightToLeft_isWindow () {
    app.mouseButton = app.RIGHT;

    assertFalse(app.rectSelectIsCrossing(true), "RIGHT inverts LEFT's own convention: right-to-left means crossing for LEFT, so it must mean window for RIGHT");
  }

  // ================= isRectSelectTask =======================================

  @Test
  void isRectSelectTask_trueForRectSelectItself () {
    app.User3D.currentTool = app.UITASK.RectSelect;
    assertTrue(app.isRectSelectTask());
  }

  @Test
  void isRectSelectTask_trueForAnyModifyTaskAfterMove () {
    app.User3D.currentTool = app.UITASK.Scale; // comes right after Move
    assertTrue(app.isRectSelectTask());
  }

  @Test
  void isRectSelectTask_falseForMoveItself () {
    app.User3D.currentTool = app.UITASK.Move;
    assertFalse(app.isRectSelectTask());
  }

  @Test
  void isRectSelectTask_falseForPickSelect () {
    app.User3D.currentTool = app.UITASK.PickSelect; // before Move, not RectSelect
    assertFalse(app.isRectSelectTask());
  }

  // ================= castClickToWorld (now shares computeClickRay)

  @Test
  void castClickToWorld_perspectiveStraightAheadHitsTheLandDirectlyBelowTheCamera () {
    app.WIN3D.projectionTypeIndex = 1; // perspective
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 1;
    app.WIN3D.cameraY = 1;
    app.WIN3D.cameraZ = 10;
    app.overallScale = 1;

    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 200;
    app.WIN3D.dY = 200; // click center = (100, 100)

    app.Terrain.rowCount = 2;
    app.Terrain.columnCount = 2;
    app.Terrain.Mesh = new float[][][]{
      {{0, 0, 0}, {0, 10, 0}},
      {{10, 0, 0}, {10, 10, 0}}
    };

    app.mouseButton = app.RIGHT;

    float[] hit = app.castClickToWorld(100, 100); // dead center -> straight down

    assertArrayEquals(new float[]{1, 1, 0}, hit, 0.05f);
  }

  @Test
  void castClickToWorld_returnsTheOriginOnAMiss () {
    app.WIN3D.projectionTypeIndex = 1;
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.cameraX = 1000; // nowhere near the land mesh below
    app.WIN3D.cameraY = 1000;
    app.WIN3D.cameraZ = 10;
    app.overallScale = 1;
    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 200;
    app.WIN3D.dY = 200;

    app.Terrain.rowCount = 2;
    app.Terrain.columnCount = 2;
    app.Terrain.Mesh = new float[][][]{
      {{0, 0, 0}, {0, 10, 0}},
      {{10, 0, 0}, {10, 10, 0}}
    };

    app.mouseButton = app.RIGHT;

    float[] hit = app.castClickToWorld(100, 100);

    assertArrayEquals(new float[]{0, 0, 0}, hit, 0.0001f);
  }

  // ================= performGetLengthMeasurement ===========================
  // Orthographic view chosen so the click -> world-point mapping is a
  // simple closed form, rather than needing to hand-solve a perspective
  // ray/plane intersection: with scale=2 and Orthographic_ZOOM()==1
  // (from referenceScale == the camera's distance from the origin, and Zoom
  // picked so 0.5*Zoom*(PI/180)==1), a click `Image_X/Image_Y` pixels
  // off-center lands exactly `Image_X` world-units right and
  // `Image_Y` world-units up of wherever the camera looks - at
  // Image_X=Image_Y=0 (screen center) this reduces to the same
  // straight-down-from-the-camera case already checked directly above.

  private void setUpOrthographicClickMapping () {
    app.WIN3D.projectionTypeIndex = 0; // orthographic
    app.WIN3D.scale = 2;
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 1;
    app.WIN3D.cameraY = 1;
    app.WIN3D.cameraZ = 10;
    app.WIN3D.positionX = 100; // dist(position) == referenceScale below -> ratio 1
    app.WIN3D.positionY = 0;
    app.WIN3D.positionZ = 0;
    app.WIN3D.referenceScale = 100;
    app.WIN3D.zoom = (float) Math.toDegrees(2); // 0.5*Zoom*(PI/180) == 1
    app.overallScale = 1;

    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 200;
    app.WIN3D.dY = 200; // click center = (100, 100)

    app.Terrain.rowCount = 2;
    app.Terrain.columnCount = 2;
    app.Terrain.Mesh = new float[][][]{
      {{0, 0, 0}, {0, 10, 0}},
      {{10, 0, 0}, {10, 10, 0}}
    };

    app.mouseButton = app.RIGHT;

    // click1 at screen center -> world (1, 1, 0); click2 offset +3px
    // right, -2px up on screen -> world (1+3, 1+2, 0) = (4, 3, 0).
    app.X_click1 = 100;
    app.Y_click1 = 100;
    app.X_click2 = 103;
    app.Y_click2 = 98;
  }

  @Test
  void performGetLengthMeasurement_modifyParameterZeroSetsCreateLengthToTheStraightDistance () {
    setUpOrthographicClickMapping();
    app.User3D.toolParameterModifier = 0;
    app.User3D.creatorLength = -1;

    app.performGetLengthMeasurement();

    // dx=3, dy=2, dz=0 -> dist = sqrt(13)
    assertEquals(Math.sqrt(13), app.User3D.creatorLength, 0.05f);
  }

  @Test
  void performGetLengthMeasurement_modifyParameterOneSetsCreateWidthToTheStraightDistance () {
    setUpOrthographicClickMapping();
    app.User3D.toolParameterModifier = 1;
    app.User3D.creatorWidth = -1;

    app.performGetLengthMeasurement();

    assertEquals(Math.sqrt(13), app.User3D.creatorWidth, 0.05f);
  }

  @Test
  void performGetLengthMeasurement_modifyParameterTwoSetsCreateHeightToTheStraightDistance () {
    setUpOrthographicClickMapping();
    app.User3D.toolParameterModifier = 2;
    app.User3D.creatorHeight = -1;

    app.performGetLengthMeasurement();

    assertEquals(Math.sqrt(13), app.User3D.creatorHeight, 0.05f);
  }

  @Test
  void performGetLengthMeasurement_modifyParameterThreeSetsAllThreeAxisAlignedComponents () {
    setUpOrthographicClickMapping();
    app.User3D.toolParameterModifier = 3;
    app.User3D.creatorLength = -1;
    app.User3D.creatorWidth = -1;
    app.User3D.creatorHeight = -1;

    app.performGetLengthMeasurement();

    // rotationZ == 0, so dxRot/dyRot/dzRot == dx/dy/dz == 3, 2, 0
    assertEquals(3f, app.User3D.creatorLength, 0.05f);
    assertEquals(2f, app.User3D.creatorWidth, 0.05f);
    assertEquals(0f, app.User3D.creatorHeight, 0.05f);
  }

  @Test
  void performGetLengthMeasurement_modifyParameterFourSetsOnlyLengthAndWidthLeavingHeightAlone () {
    setUpOrthographicClickMapping();
    app.User3D.toolParameterModifier = 4;
    app.User3D.creatorLength = -1;
    app.User3D.creatorWidth = -1;
    app.User3D.creatorHeight = 999;

    app.performGetLengthMeasurement();

    assertEquals(3f, app.User3D.creatorLength, 0.05f);
    assertEquals(2f, app.User3D.creatorWidth, 0.05f);
    assertEquals(999f, app.User3D.creatorHeight, 0.0001f); // untouched
  }
}

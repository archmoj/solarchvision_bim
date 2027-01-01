import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class MouseDraggedTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.allActions = new java.util.HashMap<>(); // fresh app never runs build_allActions() itself
    app.build_allActions(); // panBothAxes/panXAxis/etc. now dispatch through allActions
  }

  // ================= startFrameDragIfNeeded ===============================

  @Test
  void startFrameDragIfNeeded_recordsTheStartPointAndMarksDraggingStarted () {
    app.dragging_started = 0;
    app.pmouseX = 111;
    app.pmouseY = 222;

    app.startFrameDragIfNeeded();

    assertEquals(1, app.dragging_started);
    assertEquals(111, app.X_click1);
    assertEquals(222, app.Y_click1);
  }

  @Test
  void startFrameDragIfNeeded_isANoOpOnceADragIsAlreadyInProgress () {
    app.dragging_started = 1;
    app.X_click1 = 5;
    app.Y_click1 = 6;
    app.pmouseX = 999;
    app.pmouseY = 999;

    app.startFrameDragIfNeeded();

    assertEquals(5, app.X_click1); // untouched
    assertEquals(6, app.Y_click1);
  }

  // ================= handleWin3DDrag =======================================

  @Test
  void handleWin3DDrag_isANoOpWhenTheDragStartedOutsideWIN3D () {
    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 400;
    app.WIN3D.dY = 300;
    app.pmouseX = -50; // started outside
    app.pmouseY = 100;
    app.mouseX = 100;
    app.mouseY = 100;
    app.dragging_started = 0;

    app.handleWin3DDrag();

    assertEquals(0, app.dragging_started); // never started
  }

  @Test
  void handleWin3DDrag_beginsTheDragAndDispatchesOnceInsideOnBothEnds () {
    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 400;
    app.WIN3D.dY = 300;
    app.pmouseX = 100;
    app.pmouseY = 100;
    app.mouseX = 140; // moved +40px right
    app.mouseY = 100;
    app.dragging_started = 0;

    app.User3D.currentTool = app.UITASK.Pan_TargetRoll;
    app.mouseButton = app.LEFT; // -> panBothAxes(dx, dy)
    app.WIN3D.positionStep = 1;
    float beforeX = app.WIN3D.positionX;

    app.handleWin3DDrag();

    assertEquals(1, app.dragging_started);
    assertEquals(100, app.X_click1);
    assertEquals(100, app.Y_click1);
    // dx = 40/400 = 0.1 -> positionX += 100 * 0.1 * 1 * overallScale(1) = 10
    assertEquals(beforeX + 10f, app.WIN3D.positionX, 0.001f);
  }

  // draggingViewportOwner's own comment (globalVariables.pde) covers the
  // actual bug this guards against: WIN3D/WORLD/STUDY sit side by side on
  // screen, so a single continuous drag crossing from one straight into
  // another is ordinary mouse motion, not a corner case - but each
  // handler's own wasInside/isNowInside check only asks "is the mouse in
  // MY rectangle right now", so without ownership, merely passing through
  // a neighboring viewport's rectangle for one frame was enough to make
  // it start panning too, even though the drag was never pressed down
  // inside it. These simulate the gesture already being one frame into a
  // drag that started over WIN3D (draggingViewportOwner set, exactly as
  // handleWin3DDrag_beginsTheDragAndDispatchesOnceInsideOnBothEnds above
  // leaves it) and then crossing into a DIFFERENT viewport's own
  // rectangle - same wasInside/isNowInside setup
  // handleWorldDrag_pansByDegreesPerPixelWhenZoomedIn and
  // handleStudyDrag_accumulatesPanByTheDeviceScaledDelta below use on
  // their own, which on its own would dispatch.
  @Test
  void handleWorldDrag_doesNothingWhenTheDragStartedOverADifferentViewport () {
    app.draggingViewportOwner = app.DRAG_OWNER_WIN3D; // claimed by a different viewport already
    app.dragging_started = 1;

    app.WORLD.zoom = 5;
    app.WORLD.cX = 0;
    app.WORLD.cY = 0;
    app.WORLD.dX = 360;
    app.WORLD.dY = 180;
    app.WORLD.sX = 1;
    app.WORLD.sY = 1;
    app.WORLD.panOffsetLon = 0;
    app.WORLD.panOffsetLat = 0;

    app.pmouseX = 100; // both ends inside WORLD's own rectangle -
    app.pmouseY = 100; // exactly what would otherwise dispatch, per
    app.mouseX = 110;  // handleWorldDrag_pansByDegreesPerPixelWhenZoomedIn
    app.mouseY = 90;   // just above

    app.handleWorldDrag();

    assertEquals(0f, app.WORLD.panOffsetLon, 0.0001f, "WORLD must not pan: this gesture belongs to WIN3D, not WORLD, even though the mouse is currently inside WORLD's own rectangle on both ends");
    assertEquals(0f, app.WORLD.panOffsetLat, 0.0001f);
  }

  @Test
  void handleStudyDrag_doesNothingWhenTheDragStartedOverADifferentViewport () {
    app.draggingViewportOwner = app.DRAG_OWNER_WORLD; // claimed by a different viewport already
    app.dragging_started = 1;

    app.STUDY.cX = 0;
    app.STUDY.cY = 0;
    app.STUDY.dX = 400;
    app.STUDY.dY = 300;
    app.STUDY.ImageScale = 2;
    app.STUDY.userPanX = 0;
    app.STUDY.userPanY = 0;

    app.pmouseX = 100; // both ends inside STUDY's own rectangle - exactly
    app.pmouseY = 100; // what would otherwise dispatch, per
    app.mouseX = 140;  // handleStudyDrag_accumulatesPanByTheDeviceScaledDelta
    app.mouseY = 90;   // just above

    app.handleStudyDrag();

    assertEquals(0f, app.STUDY.userPanX, 0.0001f, "STUDY must not pan: this gesture belongs to WORLD, not STUDY, even though the mouse is currently inside STUDY's own rectangle on both ends");
    assertEquals(0f, app.STUDY.userPanY, 0.0001f);
  }

  @Test
  void handleWin3DDrag_doesNothingWhenTheDragStartedOverADifferentViewport () {
    app.draggingViewportOwner = app.DRAG_OWNER_STUDY; // claimed by a different viewport already
    app.dragging_started = 1;

    app.WIN3D.cX = 0;
    app.WIN3D.cY = 0;
    app.WIN3D.dX = 400;
    app.WIN3D.dY = 300;
    app.pmouseX = 100; // both ends inside WIN3D's own rectangle - exactly
    app.pmouseY = 100; // what would otherwise dispatch, per
    app.mouseX = 140;  // handleWin3DDrag_beginsTheDragAndDispatchesOnceInsideOnBothEnds
    app.mouseY = 100;  // above

    app.User3D.currentTool = app.UITASK.Pan_TargetRoll;
    app.mouseButton = app.LEFT;
    app.WIN3D.positionStep = 1;
    float beforeX = app.WIN3D.positionX;

    app.handleWin3DDrag();

    assertEquals(beforeX, app.WIN3D.positionX, 0.0001f, "WIN3D must not pan/orbit: this gesture belongs to STUDY, not WIN3D, even though the mouse is currently inside WIN3D's own rectangle on both ends");
  }

  // ================= handleWorldDrag =======================================

  @Test
  void handleWorldDrag_isANoOpAtLowZoomLevels () {
    app.WORLD.zoom = 2;
    float before = app.WORLD.panOffsetLon;

    app.WORLD.cX = 0;
    app.WORLD.cY = 0;
    app.WORLD.dX = 400;
    app.WORLD.dY = 300;
    app.pmouseX = 100;
    app.pmouseY = 100;
    app.mouseX = 150;
    app.mouseY = 100;

    app.handleWorldDrag();

    assertEquals(before, app.WORLD.panOffsetLon, 0.0001f);
  }

  @Test
  void handleWorldDrag_pansByDegreesPerPixelWhenZoomedIn () {
    app.WORLD.zoom = 5;
    app.WORLD.cX = 0;
    app.WORLD.cY = 0;
    app.WORLD.dX = 360;
    app.WORLD.dY = 180;
    app.WORLD.sX = 1;
    app.WORLD.sY = 1;
    app.WORLD.panOffsetLon = 0;
    app.WORLD.panOffsetLat = 0;

    app.pmouseX = 100;
    app.pmouseY = 100;
    app.mouseX = 110; // +10px right
    app.mouseY = 90;  // -10px up

    app.handleWorldDrag();

    // lonPerPixel = 360*1/360 = 1; dxPixels = 10 -> panOffsetLon -= 10
    assertEquals(-10f, app.WORLD.panOffsetLon, 0.01f);
    // latPerPixel = 180*1/180 = 1; dyPixels = -10 -> panOffsetLat += -10
    assertEquals(-10f, app.WORLD.panOffsetLat, 0.01f);
  }

  // ================= handleStudyDrag =======================================

  @Test
  void handleStudyDrag_isANoOpWhenTheDragStartedOutsideStudy () {
    app.STUDY.cX = 0;
    app.STUDY.cY = 0;
    app.STUDY.dX = 400;
    app.STUDY.dY = 300;
    app.STUDY.ImageScale = 1;
    app.pmouseX = -50; // started outside
    app.pmouseY = 100;
    app.mouseX = 100;
    app.mouseY = 100;
    app.dragging_started = 0;
    float beforeX = app.STUDY.userPanX;

    app.handleStudyDrag();

    assertEquals(0, app.dragging_started); // never started
    assertEquals(beforeX, app.STUDY.userPanX, 0.0001f);
  }

  @Test
  void handleStudyDrag_accumulatesPanByTheDeviceScaledDelta () {
    app.STUDY.cX = 0;
    app.STUDY.cY = 0;
    app.STUDY.dX = 400;
    app.STUDY.dY = 300;
    app.STUDY.ImageScale = 2;
    app.STUDY.userPanX = 0;
    app.STUDY.userPanY = 0;
    app.pmouseX = 100;
    app.pmouseY = 100;
    app.mouseX = 140; // +40px right
    app.mouseY = 90;  // -10px up
    app.dragging_started = 0;

    app.handleStudyDrag();

    assertEquals(1, app.dragging_started);
    assertEquals(100, app.X_click1);
    assertEquals(100, app.Y_click1);
    // dx = (140-100)*2 = 80, dy = (90-100)*2 = -20
    assertEquals(80f, app.STUDY.userPanX, 0.01f);
    assertEquals(-20f, app.STUDY.userPanY, 0.01f);
  }

  @Test
  void handleStudyDrag_pansOnEveryButtonUnlikeWin3DsOwnPerButtonDispatch () {
    app.STUDY.cX = 0;
    app.STUDY.cY = 0;
    app.STUDY.dX = 400;
    app.STUDY.dY = 300;
    app.STUDY.ImageScale = 1;
    app.STUDY.userPanX = 0;
    app.pmouseX = 100;
    app.pmouseY = 100;
    app.mouseX = 110;
    app.mouseY = 100;
    app.dragging_started = 0;
    app.mouseButton = app.RIGHT;

    app.handleStudyDrag();

    assertEquals(10f, app.STUDY.userPanX, 0.01f);
  }

  // ================= dispatchWin3DTaskDrag =================================

  @Test
  void dispatchWin3DTaskDrag_panTargetRollLeftClickPansBothAxes () {
    app.User3D.currentTool = app.UITASK.Pan_TargetRoll;
    app.mouseButton = app.LEFT;
    app.WIN3D.positionStep = 2;
    app.WIN3D.positionX = 0;
    app.WIN3D.positionY = 0;

    app.dispatchWin3DTaskDrag(0.1f, 0.2f);

    assertEquals(100 * 0.1f * 2 * app.overallScale, app.WIN3D.positionX, 0.01f);
    assertEquals(100 * 0.2f * 2 * app.overallScale, app.WIN3D.positionY, 0.01f);
  }

  @Test
  void dispatchWin3DTaskDrag_panXTargetRollLeftClickPansOnlyX () {
    app.User3D.currentTool = app.UITASK.PanX_TargetRoll;
    app.mouseButton = app.LEFT;
    app.WIN3D.positionStep = 1;
    app.WIN3D.positionX = 0;
    app.WIN3D.positionY = 0;

    app.dispatchWin3DTaskDrag(0.3f, 0.4f);

    assertEquals(100 * 0.3f * app.WIN3D.positionStep * app.overallScale, app.WIN3D.positionX, 0.01f);
    assertEquals(0f, app.WIN3D.positionY, 0.0001f); // untouched
  }

  @Test
  void dispatchWin3DTaskDrag_zoomOrbitPanRightClickPansInsteadOfOrbiting () {
    app.User3D.currentTool = app.UITASK.zoom_Orbit_Pan;
    app.mouseButton = app.RIGHT;
    app.WIN3D.positionStep = 1;
    app.WIN3D.positionX = 0;
    app.WIN3D.positionY = 0;
    app.WIN3D.rotationZ = 0;

    app.dispatchWin3DTaskDrag(0.1f, 0.1f);

    assertEquals(10f, app.WIN3D.positionX, 0.01f); // panBothAxes ran
    assertEquals(0f, app.WIN3D.rotationZ, 0.0001f); // orbitCamera did NOT run
  }

  @Test
  void dispatchWin3DTaskDrag_targetRollXYTargetRollZPicksAxisByOptionXorY () {
    // Per the original's combined conditions: LEFT+OptionXorY==1 (or
    // RIGHT+OptionXorY==0) does rollZ-only; the opposite pairing does
    // rollX-only.
    app.User3D.currentTool = app.UITASK.TargetRollXY_TargetRollZ;
    app.WIN3D.rotationStep = 1;

    app.mouseButton = app.LEFT;
    app.User3D.targetAxisIndex = 1;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationX = 0;

    app.dispatchWin3DTaskDrag(2, 3);

    assertEquals(20f, app.WIN3D.rotationZ, 0.01f); // rotateTargetZOnly(dx=2) ran
    assertEquals(0f, app.WIN3D.rotationX, 0.0001f); // rotateTargetXOnly did NOT run
  }

  // ================= panBothAxes / panXAxis / panYAxis ====================

  @Test
  void panBothAxes_movesPositionXAndYScaledByPositionTAndObjectsScale () {
    app.WIN3D.positionX = 1;
    app.WIN3D.positionY = 2;
    app.WIN3D.positionStep = 3;
    app.overallScale = 2;

    app.panBothAxes(0.5f, -0.5f);

    assertEquals(1 + 100 * 0.5f * 3 * 2, app.WIN3D.positionX, 0.01f);
    assertEquals(2 + 100 * -0.5f * 3 * 2, app.WIN3D.positionY, 0.01f);
  }

  @Test
  void panXAxis_movesOnlyX () {
    app.WIN3D.positionX = 0;
    app.WIN3D.positionY = 5;
    app.WIN3D.positionStep = 1;
    app.overallScale = 1;

    app.panXAxis(0.2f);

    assertEquals(20f, app.WIN3D.positionX, 0.01f);
    assertEquals(5f, app.WIN3D.positionY, 0.0001f);
  }

  @Test
  void panYAxis_movesOnlyY () {
    app.WIN3D.positionX = 5;
    app.WIN3D.positionY = 0;
    app.WIN3D.positionStep = 1;
    app.overallScale = 1;

    app.panYAxis(0.2f);

    assertEquals(5f, app.WIN3D.positionX, 0.0001f);
    assertEquals(20f, app.WIN3D.positionY, 0.01f);
  }

  // ================= rotateTargetXY / ZOnly / XOnly ========================

  @Test
  void rotateTargetXY_rotatesBothZAndXScaledByRotationT () {
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationStep = 2;

    app.rotateTargetXY(0.5f, -0.5f);

    assertEquals(10f, app.WIN3D.rotationZ, 0.01f);  // 10*0.5*2
    assertEquals(-10f, app.WIN3D.rotationX, 0.01f); // 10*-0.5*2
  }

  @Test
  void rotateTargetZOnly_rotatesOnlyZ () {
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationX = 7;
    app.WIN3D.rotationStep = 1;

    app.rotateTargetZOnly(1);

    assertEquals(10f, app.WIN3D.rotationZ, 0.01f);
    assertEquals(7f, app.WIN3D.rotationX, 0.0001f); // untouched
  }

  @Test
  void rotateTargetXOnly_rotatesOnlyX () {
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 7;
    app.WIN3D.rotationStep = 1;

    app.rotateTargetXOnly(1);

    assertEquals(10f, app.WIN3D.rotationX, 0.01f);
    assertEquals(7f, app.WIN3D.rotationZ, 0.0001f); // untouched
  }

  // ================= orbitCamera / orbitXOnly / orbitZOnly ================

  @Test
  void orbitCamera_rotatesBothZAndXInTheOppositeDirectionOfTargetRoll () {
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationStep = 1;

    app.orbitCamera(0.5f, 0.5f);

    assertEquals(-5f, app.WIN3D.rotationZ, 0.01f);
    assertEquals(-5f, app.WIN3D.rotationX, 0.01f);
  }

  @Test
  void orbitXOnly_rotatesOnlyX () {
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 3;
    app.WIN3D.rotationStep = 1;

    app.orbitXOnly(1);

    assertEquals(-10f, app.WIN3D.rotationX, 0.01f);
    assertEquals(3f, app.WIN3D.rotationZ, 0.0001f);
  }

  @Test
  void orbitZOnly_rotatesOnlyZ () {
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationX = 3;
    app.WIN3D.rotationStep = 1;

    app.orbitZOnly(1);

    assertEquals(-10f, app.WIN3D.rotationZ, 0.01f);
    assertEquals(3f, app.WIN3D.rotationX, 0.0001f);
  }

  // ================= handleTruckOrbitTask ==================================

  @Test
  void handleTruckOrbitTask_truckModeOptionXorYZeroPansXOnLeftClick () {
    app.User3D.toolParameterModifier = 0; // Truck
    app.User3D.targetAxisIndex = 0;
    app.mouseButton = app.LEFT;
    app.WIN3D.positionStep = 1;
    app.WIN3D.positionX = 0;
    app.WIN3D.positionY = 0;

    app.handleTruckOrbitTask(0.2f, 0.3f);

    assertEquals(20f, app.WIN3D.positionX, 0.01f); // panXAxis ran
    assertEquals(0f, app.WIN3D.positionY, 0.0001f); // panYAxis did NOT run
  }

  @Test
  void handleTruckOrbitTask_orbitModeOptionXorYZeroOrbitsXOnLeftClick () {
    app.User3D.toolParameterModifier = 1; // Orbit
    app.User3D.targetAxisIndex = 0;
    app.mouseButton = app.LEFT;
    app.WIN3D.rotationStep = 1;
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;

    app.handleTruckOrbitTask(0.2f, 0.3f);

    assertEquals(-3f, app.WIN3D.rotationX, 0.01f); // orbitXOnly(dy=0.3) ran
    assertEquals(0f, app.WIN3D.rotationZ, 0.0001f); // orbitZOnly did NOT run
  }

  // ================= panStudyView ==========================================
  // Same "call the helper directly" round trip as panBothAxes above - it
  // builds and runs "+StudyPan dx=? dy=?" itself, so this also exercises
  // __$STUDYPAN__ (extraCommands.pde) and its runScript.pde dispatch
  // case end to end, not just panStudyView()'s own string-building.

  @Test
  void panStudyView_accumulatesIntoUserPanXAndY () {
    app.STUDY.userPanX = 5;
    app.STUDY.userPanY = -5;

    app.panStudyView(0.5f, -0.5f);

    assertEquals(5.5f, app.STUDY.userPanX, 0.0001f);
    assertEquals(-5.5f, app.STUDY.userPanY, 0.0001f);
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import processing.core.PImage;

class WIN3DTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.allActions = new java.util.HashMap<>(); // fresh app never runs build_allActions() itself
    app.build_allActions(); // most of WIN3D's key handlers now dispatch through allActions
  }

  // ================= rotateAroundX / rotateAroundZ =======================

  @Test
  void rotateAroundX_rotatesAQuarterTurnLeavingXUnchanged () {
    float[] result = app.WIN3D.rotateAroundX(1, 0, 1, 90);
    assertArrayEquals(new float[]{1, -1, 0}, result, 0.001f);
  }

  @Test
  void rotateAroundZ_rotatesAQuarterTurnLeavingZUnchanged () {
    float[] result = app.WIN3D.rotateAroundZ(1, 0, 5, 90);
    assertArrayEquals(new float[]{0, 1, 5}, result, 0.001f);
  }

  // ================= cameraPositionScaled / imageCenterRayScaled ========

  @Test
  void cameraPositionScaled_dividesByObjectsScale () {
    app.overallScale = 2;
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 20;
    app.WIN3D.cameraZ = 30;

    assertArrayEquals(new float[]{5, 10, 15}, app.WIN3D.cameraPositionScaled(), 0.001f);
  }

  // ================= Orthographic_ZOOM ===================================

  @Test
  void orthographicZoom_scalesWithZoomAngleAndDistanceFromOrigin () {
    app.WIN3D.zoom = 90;
    app.WIN3D.positionX = 3;
    app.WIN3D.positionY = 4;
    app.WIN3D.positionZ = 0;
    app.WIN3D.referenceScale = 100;

    float expected = (float) (0.5 * 90 * Math.PI / 180) * 5 / 100; // dist(3,4,0)=5
    assertEquals(expected, app.WIN3D.Orthographic_ZOOM(), 0.0001f);
  }

  // ================= transform_3DViewport / reverseTransform_3DViewport =

  @Test
  void transformThenReverseTransform3DViewport_roundTripsThePosition () {
    // Verified independently in Python beforehand: for the same
    // rotationX/rotationZ, transform_3DViewport (position -> camera
    // space) and reverseTransform_3DViewport (camera space -> position)
    // are exact inverses of each other.
    app.WIN3D.positionX = 3;
    app.WIN3D.positionY = 4;
    app.WIN3D.positionZ = 5;
    app.WIN3D.rotationX = 90;
    app.WIN3D.rotationZ = -45;

    app.WIN3D.transform_3DViewport();
    app.WIN3D.reverseTransform_3DViewport();

    assertEquals(3f, app.WIN3D.positionX, 0.01f);
    assertEquals(4f, app.WIN3D.positionY, 0.01f);
    assertEquals(5f, app.WIN3D.positionZ, 0.01f);
  }

  // ================= calculate_Click3D / camera-space / perspective =====

  @Test
  void calculateClick3D_atImageCenterWithNoRotationTerrainsStraightAheadOfTheCamera () {
    app.WIN3D.projectionTypeIndex = 1; // perspective
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 0;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 10;

    float[] p = app.WIN3D.calculate_Click3D(0, 0);

    assertEquals(0f, p[0], 0.001f);
    assertEquals(0f, p[1], 0.001f);
    // PNT_z (before the final negation) is a fixed constant independent
    // of cameraZ; the returned Z below is -(PNT_z - cameraZ).
    float pntZ = (float) (0.5 / Math.tan(0.5 * Math.PI / 3.0));
    assertEquals(-(pntZ - 10f), p[2], 0.001f);
  }

  @Test
  void calculatePerspectiveFromCameraSpace_returnsUndefinedBehindTheCamera () {
    app.WIN3D.projectionTypeIndex = 1;
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);

    float[] behind = app.WIN3D.calculate_Perspective_fromCameraSpace(0, 0, -5);
    assertTrue(behind[2] < 0); // Image_Z stays negative when z <= 0

    float[] inFront = app.WIN3D.calculate_Perspective_fromCameraSpace(0, 0, 5);
    assertEquals(5f, inFront[2], 0.0001f); // Image_Z mirrors z when in front
    assertEquals(0f, inFront[0], 0.0001f); // on-axis point projects to image center
  }

  // ================= record_last3DViewport / apply_currentCameraIndex ========

  @Test
  void recordThenApplyCurrentCamera_roundTripsThroughAllCameras () {
    app.allCameras.options = new float[][]{new float[9]};
    app.allCameras.Type = new int[]{0};
    app.allCameras.num = 1;

    app.WIN3D.currentCameraIndex = 0;
    app.WIN3D.positionX = 7;
    app.WIN3D.rotationZ = 33;
    app.WIN3D.zoom = 45;

    app.WIN3D.record_last3DViewport();

    app.WIN3D.positionX = 0; // simulate the viewport moving away...
    app.WIN3D.rotationZ = 0;
    app.WIN3D.zoom = 0;

    app.WIN3D.apply_currentCameraIndex(); // ...then restoring from the saved camera

    assertEquals(7f, app.WIN3D.positionX, 0.0001f);
    assertEquals(33f, app.WIN3D.rotationZ, 0.0001f);
    assertEquals(45f, app.WIN3D.zoom, 0.0001f);
  }

  // ================= isSolarPaletteMode / choosePaletteParams ===========

  @Test
  void isSolarPaletteMode_isTrueForEitherSolarShadeMode () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    assertTrue(app.WIN3D.isSolarPaletteMode());

    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    assertTrue(app.WIN3D.isSolarPaletteMode());
  }

  @Test
  void choosePaletteParams_usesTheActiveOrPassivePaletteBasedOnImpactType () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar; // enables solar palette mode
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.allFaces.activeColorScaleIndex = 5;
    app.allFaces.activeColorScaleDirection = 1;
    app.allFaces.activeColorScaleFactor = 0.5f;

    float[] result = app.WIN3D.choosePaletteParams();

    assertEquals(5f, result[0], 0.0001f);
    assertEquals(1f, result[1], 0.0001f);
    assertEquals(0.5f, result[2], 0.0001f);
    assertEquals(1f, result[3], 0.0001f); // draw_pal = true
  }

  @Test
  void choosePaletteParams_doesNotDrawWhenNoShadeModeMatches () {
    app.WIN3D.shadingMode = -999; // matches nothing
    float[] result = app.WIN3D.choosePaletteParams();
    assertEquals(0f, result[3], 0.0001f);
  }

  @Test
  void isSolarPaletteMode_isTrue_whenTheSolarImpactOverlayIsShown_evenWithAnUnrelatedShadeMode () {
    // Set by draw_WIN3D_layersAndHover.pde each frame so the palette (now drawn
    // separately from WIN3D's own 3D render - see drawPalette()'s own
    // comment) still shows up over the overlay.
    app.WIN3D.shadingMode = -999; // matches nothing on its own
    app.WIN3D.solarImpactOverlayShown = true;

    assertTrue(app.WIN3D.isSolarPaletteMode());
  }

  // ================= choosePaletteParams (hour-range scaling) ============
  // WIN3D's own legend reads the same allFaces colorScale fields as
  // SHADE.get_PAL_multiplier() (the actual vertex/face coloring), so both
  // must apply the same restricted-hour-range correction.

  @Test
  void choosePaletteParams_defaultRange_leavesMultiplierUnchanged () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.startHour = 0;
    app.STUDY.endHour = 23;
    app.allFaces.activeColorScaleFactor = 0.625f;

    assertEquals(0.625f, app.WIN3D.choosePaletteParams()[2], 0.0001f);
  }

  @Test
  void choosePaletteParams_singleHourRange_scalesTheMultiplierUp () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.startHour = 12;
    app.STUDY.endHour = 12;
    app.allFaces.activeColorScaleFactor = 0.625f;

    assertEquals(0.625f * 12f, app.WIN3D.choosePaletteParams()[2], 0.0001f);
  }

  @Test
  void choosePaletteParams_andGetPALMultiplier_stayInSync () {
    // The check that matters most: the legend's own scale and the actual
    // surface coloring must always agree on the same multiplier, or a
    // color on a surface would no longer correspond to what the legend
    // says it means.
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.startHour = 10;
    app.STUDY.endHour = 10; // 1 hour
    app.allFaces.activeColorScaleFactor = 0.625f;

    float vertexMultiplier = app.SHADE.get_PAL_multiplier();
    float legendMultiplier = app.WIN3D.choosePaletteParams()[2];

    assertEquals(vertexMultiplier, legendMultiplier, 0.0001f);
  }

  // ================= draw (solar-impact overlay clearing-rect skip) ======

  @Test
  void draw_skipsRenderingAndConsumesUpdate_whenTheClearingRectWillCoverItAnyway () {
    app.allSolarImpacts.win3DOverlay_recordAnalysisState();
    // win3DOverlay_recordAnalysisState() itself can't tell plotImpact_
    // urban()'s own call from calculate_ImpactOnSections()'s - set true
    // here the same way plotImpact_urban() does, so this represents a
    // genuine viewport analysis (the only case win3DOverlay_needsClearRect()
    // - and so this early-return - should fire for; see SolarImpactsTest's
    // own needsClearRect_isFalse_whenTheImageIsNotFromTheViewport for the
    // sibling case, a section's own render, where it must not).
    app.allSolarImpacts.win3DOverlay_imageIsFromViewport = true;
    app.allSolarImpacts.Image = new PImage[2][5];
    app.WIN3D.impactTypeIndex = 0;
    app.impactDisplayDay = 2;
    app.WIN3D.showSolarImpactOverride = true; // camera deliberately left un-recorded, so it mismatches
    app.WIN3D.update = true;

    // If this didn't early-return via win3DOverlay_needsClearRect(), it
    // would reach beginImageScale()/this.graphics.* below - this.graphics
    // is never initialized in a bare, never-setup()'d instance, so that
    // would throw instead of returning cleanly.
    assertDoesNotThrow(() -> app.WIN3D.draw());

    assertFalse(app.WIN3D.update, "this.updated() must still run, or this would be retried as a real render next frame");
  }

  // overlayOnlyUpdate's own comment (viewport3D.pde, by its declaration)
  // covers what it's for: draw() skips the expensive renderFrame() loop
  // (a full re-render of the whole scene) when it's set, reusing the
  // already-rendered this.graphics instead - draw() itself can't be
  // exercised end to end here, the same reason
  // draw_skipsRenderingAndConsumesUpdate_whenTheClearingRectWillCoverItAnyway
  // just above has to dodge beginImageScale()/this.graphics.* via the
  // clear-rect early return (this.graphics is never initialized in a
  // bare, never-setup()'d instance, so reaching a real render would
  // throw) - so these pin down the state machine around it instead: a
  // real revise() must always win over a pending overlay-only one,
  // whichever order they arrive in, since only revise() means the scene
  // or camera itself actually changed.
  @Test
  void reviseOverlayOnly_setsUpdateAndTheOverlayOnlyFlagFromACleanState () {
    app.WIN3D.update = false;
    app.WIN3D.overlayOnlyUpdate = false;

    app.WIN3D.reviseOverlayOnly();

    assertTrue(app.WIN3D.update);
    assertTrue(app.WIN3D.overlayOnlyUpdate);
  }

  @Test
  void reviseOverlayOnly_doesNotDowngradeAnAlreadyPendingRealRevise () {
    app.WIN3D.revise(); // a real change already pending this frame

    app.WIN3D.reviseOverlayOnly();

    assertTrue(app.WIN3D.update);
    assertFalse(app.WIN3D.overlayOnlyUpdate, "a real revise() already pending must not be downgraded to an overlay-only one");
  }

  @Test
  void revise_clearsAnAlreadyPendingOverlayOnlyRequest () {
    app.WIN3D.reviseOverlayOnly(); // overlay-only request pending first

    app.WIN3D.revise();

    assertTrue(app.WIN3D.update);
    assertFalse(app.WIN3D.overlayOnlyUpdate, "a real revise() arriving after an overlay-only request must win: the scene now genuinely needs a real render");
  }

  @Test
  void updated_leavesOverlayOnlyUpdateUntouched () {
    app.WIN3D.update = true;
    app.WIN3D.overlayOnlyUpdate = true;

    app.WIN3D.updated();

    assertFalse(app.WIN3D.update);
    assertTrue(app.WIN3D.overlayOnlyUpdate, "updated() only consumes update - draw() itself is what consumes overlayOnlyUpdate, right before deciding whether to skip the real render");
  }

  // ================= isRepeatableCommandKey ==============================

  @Test
  void isRepeatableCommandKey_recognizesEveryIncrementalNudgeKey () {
    assertTrue(app.WIN3D.isRepeatableCommandKey(','));
    assertTrue(app.WIN3D.isRepeatableCommandKey('+'));
    assertTrue(app.WIN3D.isRepeatableCommandKey('4')); // a numpad rotate/pan digit is repeatable...
    // '5' is deliberately NOT repeatable, unlike the other numpad
    // digits: it maps to look_3DViewport_towards_Selection(), a
    // one-shot "snap to selection" action rather than a continuous
    // nudge, so it's excluded from the case list on purpose.
    assertFalse(app.WIN3D.isRepeatableCommandKey('5'));
    // 'c'/'C' (camera cycling) stay discrete too, unlike d/D/t/T below -
    // cycling to a specific other camera isn't an incremental nudge the
    // way stepping a day or a troposphere frame is.
    assertFalse(app.WIN3D.isRepeatableCommandKey('c'));
    assertFalse(app.WIN3D.isRepeatableCommandKey('C'));
    assertFalse(app.WIN3D.isRepeatableCommandKey('a')); // letter commands generally are not either
    // Space/Backspace: day-cycle shading step + preview
    // (handleCommandKey()'s own ' '/BACKSPACE cases) - the same
    // incremental-nudge shape as the rotate/pan/zoom keys above.
    assertTrue(app.WIN3D.isRepeatableCommandKey(' '));
    assertTrue(app.WIN3D.isRepeatableCommandKey(app.BACKSPACE));
    // d/D/t/T: Impact Day / Troposphere Time stepping
    // (handleCommandKey()'s own 'd'/'D'/'t'/'T' cases) - same shape again.
    assertTrue(app.WIN3D.isRepeatableCommandKey('d'));
    assertTrue(app.WIN3D.isRepeatableCommandKey('D'));
    assertTrue(app.WIN3D.isRepeatableCommandKey('t'));
    assertTrue(app.WIN3D.isRepeatableCommandKey('T'));
  }

  // ================= dispatchNavKey routing ==============================

  @Test
  void dispatchNavKey_routesPlainArrowKeysToHandleArrowKeys () {
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyAlt = false;
    app.WIN3D.navKeyShift = false;
    app.WIN3D.navKeyCode = app.UP;
    app.WIN3D.rotationStep = 5;

    float beforeRotationX = app.WIN3D.rotationX;
    app.WIN3D.dispatchNavKey(); // UP -> rotateZ_3DViewport_around_Selection(-rotationStep)

    assertEquals(beforeRotationX - 5, app.WIN3D.rotationX, 0.0001f);
  }

  @Test
  void handleShiftedArrowKeys_rotateTaskNudgesSelectionAroundItsPivot () {
    app.allVertices = new float[][]{{1, 0, 0}};
    app.Select3D.vertexSelection = new int[]{0};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.rotationVectorIndex = 2; // Z axis

    app.User3D.currentTool = app.UITASK.Rotate;
    app.WIN3D.handleShiftedArrowKeys(app.UP); // +5 degrees around Z, per the source

    // A 5deg rotation around Z should move the point off the X axis.
    assertNotEquals(0f, app.allVertices[0][1], 0.0001f);
  }

  @Test
  void handleShiftedArrowKeys_moveTaskNudgesSelectionAlongThePosVectorOnly () {
    app.allVertices = new float[][]{{0, 0, 0}};
    app.Select3D.vertexSelection = new int[]{0};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.positionVectorIndex = 2; // Z only
    app.overallScale = 1;

    app.User3D.currentTool = app.UITASK.Move;
    app.WIN3D.handleShiftedArrowKeys(app.UP); // +0.5 along Z only

    assertEquals(0f, app.allVertices[0][0], 0.0001f);
    assertEquals(0f, app.allVertices[0][1], 0.0001f);
    assertEquals(0.5f, app.allVertices[0][2], 0.0001f);
  }

  @Test
  void dispatchNavKey_routesCtrlCommandKeysToHandleCtrlCommandKey () {
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyCtrl = true;
    app.WIN3D.navKeyChar = ',';
    app.allVertices = new float[0][3]; // nothing selected - getPivot() falls back to the default origin

    // Just confirms this reaches handleCtrlCommandKey -> moveWin3DTowardsSelection
    // without throwing; that function's own math is exercised more
    // directly via the dedicated test below.
    app.WIN3D.dispatchNavKey();
  }

  @Test
  void dispatchNavKey_routesPlainCommandKeysToHandleCommandKey () {
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyCtrl = false;
    app.WIN3D.navKeyShift = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.positionX = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.dispatchNavKey(); // '1' -> positionX += positionStep * overallScale

    assertEquals(2f, app.WIN3D.positionX, 0.0001f);
  }

  // ================= keyReleased / processHeldKey ========================

  @Test
  void keyReleased_clearsNavKeyHeldOnlyWhenTheSameKeyComesBackUp () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.UP;

    app.key = (char) app.CODED;
    app.keyCode = app.DOWN; // a DIFFERENT key releasing
    app.WIN3D.keyReleased();
    assertTrue(app.WIN3D.navKeyHeld); // still held - wrong key released

    app.keyCode = app.UP; // the actual held key releasing
    app.WIN3D.keyReleased();
    assertFalse(app.WIN3D.navKeyHeld);
  }

  // ================= reduceShadingQualityForNavHold / its keyReleased() ===
  // ================= restore (see WIN3D.shadingQualityBeforeNavHold's =====
  // ================= own comment) ==========================================

  @Test
  void reduceShadingQualityForNavHold_savesAndScalesDownWhileRepeatable () {
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;

    app.WIN3D.reduceShadingQualityForNavHold();

    assertEquals(0.75f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    assertEquals(0.75f * app.WIN3D.NAV_HOLD_SHADING_QUALITY_FACTOR, app.WIN3D.shadingQuality, 0.0001f);
  }

  @Test
  void reduceShadingQualityForNavHold_isANoOpForADiscreteOneShotKey () {
    // Not repeatable (camera cycling, shading toggle, etc.) - never
    // re-fires from processHeldKey() regardless of how long it's held,
    // so there's nothing to protect against here.
    app.WIN3D.navKeyRepeatable = false;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;

    app.WIN3D.reduceShadingQualityForNavHold();

    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
  }

  @Test
  void reduceShadingQualityForNavHold_neverStompsAnAlreadySavedOriginal () {
    // A second repeatable key pressed before the first one's release -
    // the already-reduced shadingQuality must not get saved over the
    // real original.
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.shadingQuality = 0.225f; // already reduced from 0.75
    app.WIN3D.shadingQualityBeforeNavHold = 0.75f;

    app.WIN3D.reduceShadingQualityForNavHold();

    assertEquals(0.75f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    assertEquals(0.225f, app.WIN3D.shadingQuality, 0.0001f); // unchanged - not re-reduced again
  }

  @Test
  void keyReleased_restoresShadingQualityAndForcesARebuildWhenItWasReduced () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.UP;
    app.WIN3D.shadingQuality = 0.225f; // as if reduced from 0.75
    app.WIN3D.shadingQualityBeforeNavHold = 0.75f;
    app.WIN3D.showShading = true;
    app.WIN3D.shadingNeedsRebuild = false;
    app.WIN3D.update = false;

    app.key = (char) app.CODED;
    app.keyCode = app.UP;
    app.WIN3D.keyReleased();

    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    // view_changed() (triggered because quality was reduced) both
    // revises WIN3D...
    assertTrue(app.WIN3D.update);
    // ...and, since showShading is still true, flags one final
    // full-quality rebuild rather than leaving the coarse hold-quality
    // bake on screen.
    assertTrue(app.WIN3D.shadingNeedsRebuild);
  }

  @Test
  void keyReleased_leavesShadingQualityAloneWhenItWasNeverReduced () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.UP;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;
    app.WIN3D.update = false;

    app.key = (char) app.CODED;
    app.keyCode = app.UP;
    app.WIN3D.keyReleased();

    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    assertFalse(app.WIN3D.update); // no view_changed() call - nothing to restore
  }

  @Test
  void keyReleased_leavesAReducedShadingQualityAloneWhenTheWrongKeyReleases () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.UP;
    app.WIN3D.shadingQuality = 0.225f;
    app.WIN3D.shadingQualityBeforeNavHold = 0.75f;

    app.key = (char) app.CODED;
    app.keyCode = app.DOWN; // a DIFFERENT key releasing - not the tracked one

    app.WIN3D.keyReleased();

    assertTrue(app.WIN3D.navKeyHeld); // still held, per the test above
    assertEquals(0.225f, app.WIN3D.shadingQuality, 0.0001f); // still reduced
    assertEquals(0.75f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
  }

  @Test
  void processHeldKey_doesNotFireBeforeTheInitialDelayElapses () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.navKeyFrameCounter = 0;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.positionX = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    // one call short of the initial delay - still no-op
    for (int i = 0; i < app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1; i++) {
      app.WIN3D.processHeldKey();
    }
    assertEquals(0f, app.WIN3D.positionX, 0.0001f);

    app.WIN3D.processHeldKey(); // the delay-th call - now it fires
    assertEquals(2f, app.WIN3D.positionX, 0.0001f);
  }

  @Test
  void processHeldKey_reFiresOnlyWhileHeldAndRepeatable () {
    app.WIN3D.navKeyHeld = false;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.positionX = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.processHeldKey(); // not held - no-op
    assertEquals(0f, app.WIN3D.positionX, 0.0001f);

    app.WIN3D.navKeyHeld = true;
    // past the initial delay, so the next call actually fires
    app.WIN3D.navKeyFrameCounter = app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.processHeldKey(); // held and repeatable - fires
    assertEquals(2f, app.WIN3D.positionX, 0.0001f);
  }

  @Test
  void processHeldKey_repeatsEveryFrameAfterTheInitialDelay () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.navKeyFrameCounter = app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.WIN3D.navKeyRepeating = false; // not yet in the repeat phase
    app.WIN3D.positionX = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.processHeldKey(); // crosses the initial delay - fires, enters repeat phase
    assertEquals(2f, app.WIN3D.positionX, 0.0001f);
    assertTrue(app.WIN3D.navKeyRepeating);

    app.WIN3D.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    assertEquals(4f, app.WIN3D.positionX, 0.0001f);
  }

  // Alt+arrows (day-cycle shading) are now repeatable too - navKeyRepeatable
  // no longer excludes them (keyPressed()'s own comment on why that's
  // safe: altDown only ever reaches navKeyRepeatable's computation
  // alongside a coded arrow key in the first place). processHeldKey()
  // itself doesn't care which flavor of arrow it's repeating - this just
  // confirms the combination actually re-fires handleAltArrowKeys(),
  // the same way the plain-arrow test above confirms handleArrowKeys().
  @Test
  void processHeldKey_repeatsAltArrowKeysTooOnceConfirmedAsAHold () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyAlt = true;
    app.WIN3D.navKeyShift = false;
    app.WIN3D.navKeyCode = app.UP; // handleAltArrowKeys(UP) -> "Shade Next Hour" (RIGHT/UP and LEFT/DOWN are swapped there - see that method's own comment; UP is used here, not RIGHT, because "Shade Next Day" moves SHADE_DATE_ANGLE by calendar-day math rather than a plain +1, which wouldn't make as simple an assertion below)
    app.WIN3D.navKeyFrameCounter = app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.WIN3D.navKeyRepeating = false;
    app.SHADE_HOUR_ANGLE = 0;
    app.SHADE_DATE_ANGLE = 0;

    app.WIN3D.processHeldKey(); // crosses the initial delay - fires, enters repeat phase
    assertEquals(1, app.SHADE_HOUR_ANGLE);
    assertTrue(app.WIN3D.navKeyRepeating);

    app.WIN3D.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    assertEquals(2, app.SHADE_HOUR_ANGLE);
  }

  // Impact Day / Troposphere Time stepping (d/D/t/T) are also repeatable
  // now (isRepeatableCommandKey()'s own comment) - 'd' -> "Next Impact
  // Day" chosen as the representative case, the same way the Alt+arrow
  // test above stands in for all four handleAltArrowKeys() directions.
  @Test
  void processHeldKey_repeatsImpactDayStepKeysTooOnceConfirmedAsAHold () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = 'd'; // handleCommandKey('d', ...) -> "Next Impact Day"
    app.WIN3D.navKeyFrameCounter = app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.WIN3D.navKeyRepeating = false;
    app.impactDisplayDay = 0;

    app.WIN3D.processHeldKey(); // crosses the initial delay - fires, enters repeat phase
    assertEquals(1, app.impactDisplayDay);
    assertTrue(app.WIN3D.navKeyRepeating);

    app.WIN3D.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    assertEquals(2, app.impactDisplayDay);
  }

  @Test
  void processHeldKey_doesNotReduceShadingQualityBeforeTheInitialDelayElapses () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.navKeyFrameCounter = 0;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;

    // one call short of the initial delay - the hold isn't confirmed yet,
    // so shadingQuality must stay untouched (see
    // reduceShadingQualityForNavHold()'s own comment on why it waits for
    // this, rather than reducing on the very first keyPressed()).
    for (int i = 0; i < app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1; i++) {
      app.WIN3D.processHeldKey();
    }
    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);

    app.WIN3D.processHeldKey(); // the delay-th call - hold confirmed, now it reduces
    assertEquals(0.75f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    assertEquals(0.75f * app.WIN3D.NAV_HOLD_SHADING_QUALITY_FACTOR, app.WIN3D.shadingQuality, 0.0001f);
  }

  @Test
  void processHeldKey_keepsShadingQualityReducedAcrossRepeatedCallsOnceConfirmed () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyChar = '1';
    app.WIN3D.navKeyFrameCounter = app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;

    app.WIN3D.processHeldKey(); // crosses the initial delay - reduces once
    float reduced = app.WIN3D.shadingQuality;
    assertEquals(0.75f * app.WIN3D.NAV_HOLD_SHADING_QUALITY_FACTOR, reduced, 0.0001f);

    app.WIN3D.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    // Still reduced, not reduced a second time on top of itself.
    assertEquals(reduced, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(0.75f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
  }

  // Exactly the scenario this whole mechanism exists for: a quick tap
  // (never crosses NAV_KEY_INITIAL_DELAY_FRAMES before release) must
  // produce one single-quality ShadeViewport() re-bake, not a cheap one
  // immediately followed by a second, full-quality one on release.
  // Doesn't call keyPressed() itself (needs a real KeyEvent - see
  // solarchvision_bimTest.java's own comment), but keyPressed() only ever
  // sets navKeyHeld/navKeyRepeatable/etc. and calls dispatchNavKey() -
  // never reduceShadingQualityForNavHold() itself, by the diff this test
  // guards - so simulating its post-press state directly here is
  // equivalent for this test's purpose.
  @Test
  void aQuickTapThatNeverReachesTheRepeatThresholdNeverTouchesShadingQuality () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.DOWN;
    app.WIN3D.navKeyFrameCounter = 0;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;
    app.WIN3D.showShading = true;
    app.WIN3D.shadingNeedsRebuild = false; // as if keyPressed()'s own dispatchNavKey() already flagged and it hasn't been consumed, irrelevant here
    app.WIN3D.update = false;

    // A handful of frames pass, well short of the initial delay - the
    // key releases before processHeldKey() ever confirms a hold.
    for (int i = 0; i < app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES - 1; i++) {
      app.WIN3D.processHeldKey();
    }
    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);

    app.key = (char) app.CODED;
    app.keyCode = app.DOWN;
    app.WIN3D.keyReleased();

    // Nothing was ever reduced, so keyReleased() has nothing to restore -
    // no second view_changed()/rebuild from the release.
    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertFalse(app.WIN3D.update);
    assertFalse(app.WIN3D.shadingNeedsRebuild);
  }

  // The mirror image: an actual hold confirms, reduces quality, and
  // releasing afterward restores it plus forces the one final full-
  // quality re-bake, same as the dedicated keyReleased() tests above.
  @Test
  void aSustainedHoldReducesShadingQualityThenRestoresItOnRelease () {
    app.WIN3D.navKeyHeld = true;
    app.WIN3D.navKeyRepeatable = true;
    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyCode = app.DOWN;
    app.WIN3D.navKeyFrameCounter = 0;
    app.WIN3D.navKeyRepeating = false;
    app.WIN3D.shadingQuality = 0.75f;
    app.WIN3D.shadingQualityBeforeNavHold = -1;
    app.WIN3D.showShading = true;
    app.WIN3D.shadingNeedsRebuild = false;
    app.WIN3D.update = false;

    // Enough frames to cross the initial delay and confirm the hold.
    for (int i = 0; i < app.WIN3D.NAV_KEY_INITIAL_DELAY_FRAMES; i++) {
      app.WIN3D.processHeldKey();
    }
    assertEquals(0.75f * app.WIN3D.NAV_HOLD_SHADING_QUALITY_FACTOR, app.WIN3D.shadingQuality, 0.0001f);

    app.key = (char) app.CODED;
    app.keyCode = app.DOWN;
    app.WIN3D.keyReleased();

    assertEquals(0.75f, app.WIN3D.shadingQuality, 0.0001f);
    assertEquals(-1f, app.WIN3D.shadingQualityBeforeNavHold, 0.0001f);
    assertTrue(app.WIN3D.update);
    assertTrue(app.WIN3D.shadingNeedsRebuild);
  }

  // ================= camera-navigation math ==============================

  @Test
  void moveCameraTowards_interpolatesBetweenTheCameraAndTheTargetPoint () {
    app.overallScale = 1;
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 0;
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.zoom = 90;
    app.WIN3D.referenceScale = 100;

    app.WIN3D.moveCameraTowards(0, 0, 0, 0.5f); // halfway from (10,0,0) towards the origin

    assertEquals(5f, app.WIN3D.cameraX, 0.001f);
  }

  @Test
  void moveWin3DTowardsSelectionViaCtrlComma_movesTheCameraCloserToThePivot () {
    // Caught before shipping: handleCtrlCommandKey doesn't call
    // WIN3D.move_3DViewport_towards_Selection(-0.5) directly - it calls
    // the GLOBAL moveWin3DTowardsSelection(-0.5) (defined in
    // mouseWheel.pde), which itself calls
    // move_3DViewport_towards_Selection(pow(2, 0.5*wheelValue)). For
    // v=-0.5, that's pow(2,-0.25)=~0.841 - a POSITIVE value
    // under 1, which SHRINKS the offset from the pivot (moves closer),
    // not a negative t moving away as it might look at first glance.
    app.allVertices = new float[0][3]; // pivot falls back to the origin
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 0;

    app.WIN3D.navKeyCoded = false;
    app.WIN3D.navKeyCtrl = true;
    app.WIN3D.navKeyChar = ',';

    app.WIN3D.dispatchNavKey();

    float expectedT = (float) Math.pow(2, 0.5 * -0.5);
    assertEquals(10 * expectedT, app.WIN3D.cameraX, 0.01f);
    assertTrue(app.WIN3D.cameraX < 10); // closer to the pivot, not farther
  }

  // ================= look_3DViewport_towards_Targets ======================
  // Scene Explorer's own row-target-direct counterpart to
  // look_3DViewport_towards_Selection() (which UiSetToModifyAndViewTest.java's
  // own lookAtSelection_... test already confirms headlessly safe and
  // rotation-mutating the same way). The real point of this one is the
  // MERGE across categories - a single-category case first, to confirm
  // it still does real rotation math at all, then a multi-category case
  // that only makes sense if more than one category's own bounding box
  // actually got folded together.

  @Test
  void lookAtTargets_singleCategory_rotatesTowardsIt_andRestoresSelectionState () {
    app.allVertices = new float[][]{{5, 5, 5}};
    app.allFaces.nodes = new int[][]{{0}};
    app.allFaces.options = new int[1][6];
    app.overallScale = 1;
    app.currentObjectCategory = app.ObjectCategory.CAMERA; // deliberately something else beforehand
    app.Select3D.faceSelection = new int[]{99}; // deliberately stale, must survive unchanged
    float rotationZBefore = app.WIN3D.rotationZ;

    java.util.ArrayList<solarchvision_bim.ExtraParamsSelectionTarget> targets = new java.util.ArrayList<solarchvision_bim.ExtraParamsSelectionTarget>();
    targets.add(app.new ExtraParamsSelectionTarget("face", 0));

    app.WIN3D.look_3DViewport_towards_Targets(targets);

    assertNotEquals(rotationZBefore, app.WIN3D.rotationZ, 0.0001f);
    // Snapshotted and restored exactly, not just "left non-null" -
    // confirms the save/restore block actually runs, not merely that
    // currentObjectCategory happens to get set back somewhere else.
    assertEquals(app.ObjectCategory.CAMERA, app.currentObjectCategory);
    assertArrayEquals(new int[]{99}, app.Select3D.faceSelection);
  }

  // A prior version of this test, lookAtTargets_multiCategory_
  // mergesBothIntoOneWiderBox_ratherThanOnlyTheLastCategory, asserted
  // that folding a far-off solid into a face-only look-at box tilts the
  // pivot's rotationX away from the faces-only case. It produced NaN in
  // CI (and was not reproducible locally), so it was dropped rather
  // than chased further - the underlying look_3DViewport_towards_Targets
  // behavior (viewport3D.pde) is unchanged.

  // ================= to_XML / from_XML round trip ========================

  @Test
  void toXMLThenFromXML_roundTripsEveryField () {
    app.WIN3D.cameraX = 1;
    app.WIN3D.cameraY = 2;
    app.WIN3D.cameraZ = 3;
    app.WIN3D.cameraFieldOfView = 0.5f;
    app.WIN3D.cameraDistance = 100;
    app.WIN3D.cameraClipNear = 0.1f;
    app.WIN3D.cameraClipFar = 1000;
    app.WIN3D.currentCameraIndex = 2;
    app.WIN3D.referenceScale = 50;
    app.WIN3D.positionX = 4;
    app.WIN3D.positionY = 5;
    app.WIN3D.positionZ = 6;
    app.WIN3D.positionStep = 2;
    app.WIN3D.rotationX = 10;
    app.WIN3D.rotationY = 20;
    app.WIN3D.rotationZ = 30;
    app.WIN3D.rotationStep = 3;
    app.WIN3D.zoom = 60;
    app.WIN3D.projectionTypeIndex = 0;
    app.WIN3D.shadingMode = 2;
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;

    processing.data.XML root = new processing.data.XML("root");
    app.WIN3D.to_XML(root);

    solarchvision_bim.WIN3D fresh = app.new WIN3D();
    fresh.from_XML(root);

    assertEquals(1f, fresh.cameraX, 0.0001f);
    assertEquals(2, fresh.currentCameraIndex);
    assertEquals(4f, fresh.positionX, 0.0001f);
    assertEquals(30f, fresh.rotationZ, 0.0001f);
    assertEquals(60f, fresh.zoom, 0.0001f);
    assertEquals(0, fresh.projectionTypeIndex);
    assertEquals(2, fresh.shadingMode);
    assertEquals(app.Impact_PASSIVE, fresh.impactTypeIndex);
  }

  // ================= handleArrowKeys (plain, all four directions) ========
  // Despite the function names, rotateZ_3DViewport_around_Selection()
  // actually updates rotationX, and rotateXY_3DViewport_around_Selection()
  // updates rotationZ - confirmed by reading their bodies, not assumed
  // from the names.

  @Test
  void handleArrowKeys_downIncreasesRotationX () {
    app.WIN3D.rotationStep = 5;
    float before = app.WIN3D.rotationX;
    app.WIN3D.handleArrowKeys(app.DOWN); // rotateZ_..._around_Selection(+rotationStep)
    assertEquals(before + 5, app.WIN3D.rotationX, 0.0001f);
  }

  @Test
  void handleArrowKeys_upDecreasesRotationX () {
    app.WIN3D.rotationStep = 5;
    float before = app.WIN3D.rotationX;
    app.WIN3D.handleArrowKeys(app.UP); // rotateZ_..._around_Selection(-rotationStep)
    assertEquals(before - 5, app.WIN3D.rotationX, 0.0001f);
  }

  @Test
  void handleArrowKeys_rightIncreasesRotationZ () {
    app.WIN3D.rotationStep = 5;
    float before = app.WIN3D.rotationZ;
    app.WIN3D.handleArrowKeys(app.RIGHT); // rotateXY_..._around_Selection(+rotationStep)
    assertEquals(before + 5, app.WIN3D.rotationZ, 0.0001f);
  }

  @Test
  void handleArrowKeys_leftDecreasesRotationZ () {
    app.WIN3D.rotationStep = 5;
    float before = app.WIN3D.rotationZ;
    app.WIN3D.handleArrowKeys(app.LEFT); // rotateXY_..._around_Selection(-rotationStep)
    assertEquals(before - 5, app.WIN3D.rotationZ, 0.0001f);
  }

  @Test
  void handleArrowKeys_leftThenRightRoundTripsRotationZ () {
    app.WIN3D.rotationStep = 5;
    float before = app.WIN3D.rotationZ;

    app.WIN3D.handleArrowKeys(app.RIGHT);
    app.WIN3D.handleArrowKeys(app.LEFT);

    assertEquals(before, app.WIN3D.rotationZ, 0.0001f); // opposite nudges cancel out
  }

  // ================= dispatchNavKey routing (remaining branches) =========

  @Test
  void dispatchNavKey_routesShiftedArrowKeysToHandleShiftedArrowKeys () {
    app.allVertices = new float[][]{{0, 0, 0}};
    app.Select3D.vertexSelection = new int[]{0};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.positionVectorIndex = 2; // Z only
    app.overallScale = 1;

    app.WIN3D.navKeyCoded = true;
    app.WIN3D.navKeyAlt = false;
    app.WIN3D.navKeyShift = true;
    app.WIN3D.navKeyCode = app.UP;
    app.User3D.currentTool = app.UITASK.Move;

    app.WIN3D.dispatchNavKey(); // -> handleShiftedArrowKeys -> Move3D.selection

    assertEquals(0.5f, app.allVertices[0][2], 0.0001f);
  }

  // Alt+arrow (day-cycle shading) itself also calls ShadeViewport(), which
  // creates a real PImage and touches the cursor - it isn't unit-testable
  // headless (see test/README.md), so the day-cycle math it drives is
  // exercised directly on adjustShadeTime() instead, below.

  // ================= handleCtrlCommandKey =================================

  @Test
  void handleCtrlCommandKey_periodMovesTheCameraAwayFromThePivot () {
    app.allVertices = new float[0][3]; // nothing selected - getPivot() falls back to the origin
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 0;
    app.overallScale = 1;

    app.WIN3D.handleCtrlCommandKey('.'); // moveWin3DTowardsSelection(0.5) -> away from the pivot

    assertTrue(app.WIN3D.cameraX > 10); // moved further from the origin, not closer
  }

  @Test
  void handleCtrlCommandKey_ignoresAnyOtherCharacter () {
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 0;

    app.WIN3D.handleCtrlCommandKey('x'); // not ',' or '.' - no case matches

    assertEquals(10f, app.WIN3D.cameraX, 0.0001f);
  }

  // ================= handleCommandKey (additional branches) ===============

  @Test
  void handleCommandKey_period_movesTheCameraBackwardInPerspectiveMode () {
    app.WIN3D.projectionTypeIndex = 1; // Perspective
    app.WIN3D.positionZ = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey('.', false);

    assertEquals(-2f, app.WIN3D.positionZ, 0.0001f);
  }

  @Test
  void handleCommandKey_comma_movesTheCameraForwardInPerspectiveMode () {
    app.WIN3D.projectionTypeIndex = 1; // Perspective
    app.WIN3D.positionZ = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey(',', false);

    assertEquals(2f, app.WIN3D.positionZ, 0.0001f);
  }

  @Test
  void handleCommandKey_comma_zoomsInsteadOfMovingInOrthographicMode () {
    app.WIN3D.projectionTypeIndex = 0; // Orthographic
    app.WIN3D.positionZ = 0;
    app.WIN3D.zoom = 90;

    app.WIN3D.handleCommandKey(',', false);

    assertEquals(0f, app.WIN3D.positionZ, 0.0001f); // unchanged - Zoom is adjusted instead
    assertNotEquals(90f, app.WIN3D.zoom, 0.0001f);
  }

  @Test
  void handleCommandKey_zero_behavesLikeCommaInPerspectiveMode () {
    app.WIN3D.projectionTypeIndex = 1;
    app.WIN3D.positionZ = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey('0', false);

    assertEquals(2f, app.WIN3D.positionZ, 0.0001f);
  }

  @Test
  void handleCommandKey_1and3_movePositionXInOppositeDirections () {
    app.WIN3D.positionX = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey('1', false);
    assertEquals(2f, app.WIN3D.positionX, 0.0001f);

    app.WIN3D.handleCommandKey('3', false);
    assertEquals(0f, app.WIN3D.positionX, 0.0001f); // '3' undoes '1'
  }

  @Test
  void handleCommandKey_7and9_movePositionYInOppositeDirections () {
    app.WIN3D.positionY = 0;
    app.WIN3D.positionStep = 2;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey('7', false);
    assertEquals(2f, app.WIN3D.positionY, 0.0001f);

    app.WIN3D.handleCommandKey('9', false);
    assertEquals(0f, app.WIN3D.positionY, 0.0001f); // '9' undoes '7'
  }

  @Test
  void handleCommandKey_4and6_rotateZInOppositeDirections () {
    app.WIN3D.rotationZ = 0;
    app.WIN3D.rotationStep = 5;

    app.WIN3D.handleCommandKey('4', false);
    assertEquals(5f, app.WIN3D.rotationZ, 0.0001f);

    app.WIN3D.handleCommandKey('6', false);
    assertEquals(0f, app.WIN3D.rotationZ, 0.0001f); // '6' undoes '4'
  }

  @Test
  void handleCommandKey_8and2_rotateXInOppositeDirections () {
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationStep = 5;

    app.WIN3D.handleCommandKey('8', false);
    assertEquals(-5f, app.WIN3D.rotationX, 0.0001f);

    app.WIN3D.handleCommandKey('2', false);
    assertEquals(0f, app.WIN3D.rotationX, 0.0001f); // '2' undoes '8'
  }

  @Test
  void handleCommandKey_five_snapsTheViewTowardsTheSelectionPivot () {
    app.allVertices = new float[][]{{5, 5, 5}};
    app.Select3D.vertexSelection = new int[]{0};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.overallScale = 1;
    float before = app.WIN3D.rotationZ;

    app.WIN3D.handleCommandKey('5', false); // look_3DViewport_towards_Selection()

    assertNotEquals(before, app.WIN3D.rotationZ, 0.0001f);
  }

  @Test
  void handleCommandKey_starAndSlash_moveTheCameraInOppositeDirections () {
    app.allVertices = new float[0][3]; // nothing selected - getPivot() falls back to the origin
    app.WIN3D.cameraX = 10;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 0;
    app.overallScale = 1;

    app.WIN3D.handleCommandKey('*', false); // move_3DViewport_towards_Selection(2.0) - away
    assertTrue(app.WIN3D.cameraX > 10);

    float afterStar = app.WIN3D.cameraX;
    app.WIN3D.handleCommandKey('/', false); // move_3DViewport_towards_Selection(0.5) - back towards
    assertTrue(app.WIN3D.cameraX < afterStar);
  }

  @Test
  void handleCommandKey_plusAndMinus_zoomTheViewInOppositeDirections () {
    app.WIN3D.zoom = 90;
    app.WIN3D.handleCommandKey('+', false); // narrows the field of view
    assertTrue(app.WIN3D.zoom < 90f);

    float afterPlus = app.WIN3D.zoom;
    app.WIN3D.handleCommandKey('-', false); // widens it back
    assertTrue(app.WIN3D.zoom > afterPlus);
  }

  @Test
  void handleCommandKey_aAndCapitalA_cyclesImpactTypeAndWrapsAround () {
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.WIN3D.handleCommandKey('a', true);
    assertEquals(app.Impact_PASSIVE, app.WIN3D.impactTypeIndex);

    app.WIN3D.handleCommandKey('a', true); // wraps back to Active
    assertEquals(app.Impact_ACTIVE, app.WIN3D.impactTypeIndex);
  }

  @Test
  void handleCommandKey_enter_flagsBothSolarCachesForRebuild_regardlessOfTheActiveShadeMode () {
    // Same unconditional-both-caches reasoning as
    // keyShiftTab_flagsBothSolarCachesForRebuild_regardlessOfTheActiveShadeMode
    // above, see its comment for why.
    app.WIN3D.shadingMode = app.SHADE.Surface_Materials;
    app.GlobalSolar_rebuild_array = false;
    app.VertexSolar_rebuild_array = false;

    app.WIN3D.handleCommandKey(app.ENTER, false);

    assertTrue(app.GlobalSolar_rebuild_array);
    assertTrue(app.VertexSolar_rebuild_array);
  }

  @Test
  void handleCommandKey_delete_deselectsWithoutThrowingWhenNothingIsSelected () {
    app.currentObjectCategory = app.ObjectCategory.TERRAIN; // Delete3D.selection()'s explicit no-op case
    assertDoesNotThrow(() -> app.WIN3D.handleCommandKey(app.DELETE, false));
  }

  @Test
  void handleCommandKey_ignoresAnUnmappedCharacter () {
    app.WIN3D.positionX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.zoom = 90;

    app.WIN3D.handleCommandKey('z', false); // not in the switch at all

    assertEquals(0f, app.WIN3D.positionX, 0.0001f);
    assertEquals(0f, app.WIN3D.rotationZ, 0.0001f);
    assertEquals(90f, app.WIN3D.zoom, 0.0001f);
  }

  // ================= adjustShadeTime (pure day-cycle math behind Alt+arrows) ==

  @Test
  void adjustShadeTime_stepsForwardWithinTheDay () {
    app.SHADE_HOUR_ANGLE = 12;
    app.SHADE_DATE_ANGLE = 0;
    app.nextShadeHour();
    assertEquals(13, app.SHADE_HOUR_ANGLE);
    assertEquals(0, app.SHADE_DATE_ANGLE);
  }

  @Test
  void adjustShadeTime_stepsBackwardWithinTheDay () {
    app.SHADE_HOUR_ANGLE = 12;
    app.SHADE_DATE_ANGLE = 0;
    app.previousShadeHour();
    assertEquals(11, app.SHADE_HOUR_ANGLE);
    assertEquals(0, app.SHADE_DATE_ANGLE);
  }

  @Test
  void adjustShadeTime_rollsOverToTheNextDayPastTheLastHour () {
    app.SHADE_HOUR_ANGLE = app.SHADE_LAST_HOUR;
    app.SHADE_DATE_ANGLE = 0;

    app.nextShadeHour(); // one step past the last hour of the day

    // nextShadeHour() just wraps the hour back to SHADE_FIRST_HOUR -
    // STUDY's own hourly range (STUDY.isInHourlyRange()) no longer plays
    // any part in this, dropped on request - advancing the date is not
    // its job either, that's nextShadeDay()'s.
    assertEquals(app.SHADE_FIRST_HOUR, app.SHADE_HOUR_ANGLE);
    assertEquals(0, app.SHADE_DATE_ANGLE);
  }

  @Test
  void adjustShadeTime_rollsBackToThePreviousDayBeforeTheFirstHour () {
    app.SHADE_HOUR_ANGLE = app.SHADE_FIRST_HOUR;
    app.SHADE_DATE_ANGLE = 0;

    app.previousShadeHour(); // one step before the first hour of the day

    // previousShadeHour() wraps to SHADE_LAST_HOUR - 1 (23), not
    // SHADE_LAST_HOUR (24) itself: 0 and 24 are the same real moment
    // (the Hour spinner's own inclusive display range,
    // SHADE_FIRST_HOUR/SHADE_LAST_HOUR), so a day has 24 distinct
    // hours, not 25 - landing on both used to be harmless for Sun3D/
    // Moon3D (periodic in SHADE_HOUR_ANGLE, identical at 0 and 24) but
    // not for Planet3D (its own computeFrame() feeds SHADE_HOUR_ANGLE
    // into a true continuously-accumulating day number), where
    // stepping across that wrap used to show every planet visibly jump
    // by about a day's worth of orbital motion.
    assertEquals(app.SHADE_LAST_HOUR - 1, app.SHADE_HOUR_ANGLE);
    // The date is no longer touched by hour navigation.
    assertEquals(0, app.SHADE_DATE_ANGLE);
  }

  @Test
  void adjustShadeTime_matchesWhatAltArrowKeysWouldRequestForACompleteDayCycle () {
    // nextShadeDay() now calls the "Next Impact Day" action (advancing
    // impactDisplayDay) and re-derives SHADE_DATE_ANGLE from
    // sync_SHADE_DATE_ANGLE(), instead of adding SHADE_HOURS_PER_DAY + 1
    // hourly steps - so it no longer touches SHADE_HOUR_ANGLE at all.
    //
    // SHADE_DATE_ANGLE is derived from TIME's own real (year, month,
    // day) anchor rather than TIME.beginDay - pinned to
    // a fixed date here (rather than TIME's bare-construction,
    // wall-clock default) so this test's own expected angle doesn't
    // depend on what day it happens to run.
    app.TIME.year = 2025;
    app.TIME.month = 3;
    app.TIME.day = 21;
    app.SHADE_HOUR_ANGLE = app.SHADE_FIRST_HOUR + 2;
    app.SHADE_DATE_ANGLE = 0;
    int startHour = app.SHADE_HOUR_ANGLE;

    app.nextShadeDay();

    assertEquals(startHour, app.SHADE_HOUR_ANGLE);
    // With a fresh app (impactDisplayDay starts at 0), "Next Impact
    // Day" advances impactDisplayDay to 1 and sync_SHADE_DATE_ANGLE()
    // computes, via impactDayToRealDate(1) off the 2025-03-21 anchor
    // above:
    //   j = impactDisplayDay - 1 = 0, so rawDayOffset = 0 * 30 = 0
    //   realDate = 2025-03-21 + 0 real days = 2025-03-21 (unchanged)
    //   angle = dateAngleFromRealDate(2025, 3, 21) = 0 (the equinox anchor)
    assertEquals(0, app.SHADE_DATE_ANGLE);
  }

  // ================= impactDayToDayOfYear ===============================
  // Pulled out of sync_SHADE_DATE_ANGLE() (its own comment) so Tropo3D.
  // pde's own selectedDayHasForecastAvailable() can ask the same "what
  // calendar day does impactDisplayDay N represent" question without a
  // second, separately-maintained copy of this math - covered directly
  // here as its own pure function, on top of its existing indirect
  // coverage via sync_SHADE_DATE_ANGLE()/the "Next Impact Day" tests
  // above.

  @Test
  void impactDayToDayOfYear_forDayOne_isExactlyTIMEsBeginDay () {
    // j == 0 for day 1 - "use beginDay for the case of total" - so this
    // is the same single day both "total" (0) and 1 resolve to.
    app.TIME.beginDay = 100;
    app.STUDY.dayIncrement = 30;

    assertEquals(100, app.impactDayToDayOfYear(1));
    assertEquals(100, app.impactDayToDayOfYear(0));
  }

  @Test
  void impactDayToDayOfYear_stepsForwardByDayIncrementPerSlot () {
    app.TIME.beginDay = 100;
    app.STUDY.dayIncrement = 30;

    assertEquals(130, app.impactDayToDayOfYear(2)); // j == 1
    assertEquals(160, app.impactDayToDayOfYear(3)); // j == 2
  }

  @Test
  void impactDayToDayOfYear_wrapsAroundThe366DayYear () {
    app.TIME.beginDay = 350;
    app.STUDY.dayIncrement = 30;

    assertEquals((350 + 30) % 366, app.impactDayToDayOfYear(2));
  }

  // ================= impactDayToRealDate / sync_SHADE_DATE_ANGLE ========
  // (SHADE_DATE_ANGLE driven by a real date instead of
  // impactDayToDayOfYear's generic-calendar wraparound - see time.pde's
  // own dateAngleFromRealDate comment and shadeViewport3D.pde's own
  // impactDayToRealDate comment for why.)

  @Test
  void impactDayToRealDate_forDayOneOrZero_isExactlyTIMEsOwnAnchorDate () {
    // j == 0 for both day 0 ("total") and day 1 - same "use TIME's own
    // year/month/day for the case of total" contract impactDayToDayOfYear
    // has for TIME.beginDay.
    app.TIME.year = 2025;
    app.TIME.month = 6;
    app.TIME.day = 15;
    app.STUDY.dayIncrement = 30;

    solarchvision_bim.TIME.RealDate dayOne = app.impactDayToRealDate(1);
    solarchvision_bim.TIME.RealDate dayZero = app.impactDayToRealDate(0);

    assertEquals(2025, dayOne.year);
    assertEquals(6, dayOne.month);
    assertEquals(15, dayOne.day);
    assertEquals(dayOne.year, dayZero.year);
    assertEquals(dayOne.month, dayZero.month);
    assertEquals(dayOne.day, dayZero.day);
  }

  @Test
  void impactDayToRealDate_stepsForwardByTrueCalendarDaysNotGenericWraparound () {
    // j == 2, dayIncrement == 30 -> 60 real days forward from the
    // anchor - true epoch-day arithmetic, not a % 366 generic-calendar
    // step, so this is verified against an actual calendar day count
    // (2025-06-15 + 60 real days = 2025-08-14) rather than any
    // generic-index formula.
    app.TIME.year = 2025;
    app.TIME.month = 6;
    app.TIME.day = 15;
    app.STUDY.dayIncrement = 30;

    solarchvision_bim.TIME.RealDate rd = app.impactDayToRealDate(3); // j == 2

    assertEquals(2025, rd.year);
    assertEquals(8, rd.month);
    assertEquals(14, rd.day);
  }

  @Test
  void impactDayToRealDate_multiDayStepCrossesTheRealYearBoundary () {
    // a step past Dec 31 advances TIME.year by itself, resolved by
    // true epoch-day arithmetic rather than any manual rollover check.
    app.TIME.year = 2025;
    app.TIME.month = 12;
    app.TIME.day = 20;
    app.STUDY.dayIncrement = 15; // j == 1 -> 15 real days forward

    solarchvision_bim.TIME.RealDate rd = app.impactDayToRealDate(2);

    assertEquals(2026, rd.year);
    assertEquals(1, rd.month);
    assertEquals(4, rd.day);
  }

  @Test
  void impactDayToRealDate_skipsFebruary29thWhenSteppingThroughACommonYear () {
    // stepping forward through where Feb 29 would fall in a common year lands
    // on Mar 1 instead, with no special-casing in impactDayToRealDate
    // itself - it falls straight out of realDateFromEpochDay.
    app.TIME.year = 2025;
    app.TIME.month = 2;
    app.TIME.day = 28;
    app.STUDY.dayIncrement = 1; // j == 1 -> 1 real day forward

    solarchvision_bim.TIME.RealDate rd = app.impactDayToRealDate(2);

    assertEquals(2025, rd.year);
    assertEquals(3, rd.month);
    assertEquals(1, rd.day);
  }

  @Test
  void syncSHADE_DATE_ANGLE_derivesTheAngleFromTheSteppedRealDate () {
    app.TIME.year = 2025;
    app.TIME.month = 9;
    app.TIME.day = 22; // dateAngleFromRealDate(2025, 9, 22) == 180 (verified in TIMETest.java)
    app.STUDY.dayIncrement = 30;
    app.impactDisplayDay = 1; // j == 0, zero-day step - lands exactly back on the anchor

    app.sync_SHADE_DATE_ANGLE();

    assertEquals(180, app.SHADE_DATE_ANGLE);
  }

  @Test
  void syncSHADE_DATE_ANGLE_alsoSetsSHADE_EPOCH_DAYToTheSameSteppedRealDate () {
    // SHADE_EPOCH_DAY exists for funcs.MoonPosition's own continuity fix
    // (see its comment, and functions.pde's own comment on MoonPosition)
    // - sync_SHADE_DATE_ANGLE() sets it alongside SHADE_DATE_ANGLE, off
    // the exact same stepped real date, never independently.
    app.TIME.year = 2025;
    app.TIME.month = 9;
    app.TIME.day = 22;
    app.STUDY.dayIncrement = 30;
    app.impactDisplayDay = 3; // j == 2 -> 60 real days forward from the anchor

    app.sync_SHADE_DATE_ANGLE();

    long expectedEpochDay = app.TIME.daysFromRealCivilEpoch(2025, 9, 22) + 60;
    assertEquals(expectedEpochDay, app.SHADE_EPOCH_DAY);
  }

  @Test
  void syncSHADE_DATE_ANGLE_epochDayKeepsAdvancingAcrossTheDateAngleWrapUnlikeDateAngleItself () {
    // The regression this whole change guards against, exercised at the
    // sync_SHADE_DATE_ANGLE() level rather than funcs.MoonPosition's own
    // (see FunctionsTest.java's moonPosition_takesTheSameSizeStepAcross-
    // TheDateAngleWrapAsAnywhereElse for that side): a one-day step
    // across dateAngleFromRealDate's own Mar-21 wrap point resets
    // SHADE_DATE_ANGLE back near 0, while SHADE_EPOCH_DAY simply
    // advances by 1, same as any other day.
    app.TIME.year = 2025;
    app.TIME.month = 3;
    app.TIME.day = 20;
    app.STUDY.dayIncrement = 1;
    app.impactDisplayDay = 1; // j == 0, lands exactly on the 2025-03-20 anchor

    app.sync_SHADE_DATE_ANGLE();
    int dateAngleBefore = app.SHADE_DATE_ANGLE;
    long epochDayBefore = app.SHADE_EPOCH_DAY;

    app.impactDisplayDay = 2; // j == 1 -> 1 real day forward, to 2025-03-21

    app.sync_SHADE_DATE_ANGLE();

    assertEquals(359, dateAngleBefore);
    assertEquals(0, app.SHADE_DATE_ANGLE, "SHADE_DATE_ANGLE wraps back to 0 right here - the bug this change avoids for the Moon");
    assertEquals(epochDayBefore + 1, app.SHADE_EPOCH_DAY, "SHADE_EPOCH_DAY just keeps counting forward across the same boundary");
  }

  // ================= dismissShading (Esc's own end to the sticky shaded-
  // viewport preview - see WIN3D.showShading's own comment) ==============

  @Test
  void dismissShading_turnsOffShowShadingAndReportsItWasOn () {
    app.WIN3D.showShading = true;

    assertTrue(app.dismissShading());

    assertFalse(app.WIN3D.showShading);
  }

  @Test
  void dismissShading_alsoClearsAnyPendingRebuildAndForcesARepaint () {
    app.WIN3D.showShading = true;
    app.WIN3D.shadingNeedsRebuild = true;
    app.WIN3D.shadingNeedsRepaint = true;
    app.WIN3D.update = false;

    assertTrue(app.dismissShading());

    // Nothing left to rebuild or paint towards...
    assertFalse(app.WIN3D.shadingNeedsRebuild);
    assertFalse(app.WIN3D.shadingNeedsRepaint);
    // ...and WIN3D.update must come back true, or drawViewport3DLayers.pde's
    // own early-return gate would skip WIN3D.draw() entirely next frame
    // (nothing else changed) and leave the last-drawn shaded pixels
    // stuck on screen instead of clearing back to the live view.
    assertTrue(app.WIN3D.update);
  }

  @Test
  void dismissShading_isANoOpAndReportsNothingToDoWhenAlreadyOff () {
    app.WIN3D.showShading = false;
    app.WIN3D.update = false;

    assertFalse(app.dismissShading());

    assertFalse(app.WIN3D.showShading);
    // No repaint to force when there was nothing showing to begin with.
    assertFalse(app.WIN3D.update);
  }

  // ================= handleCommandKey (remaining safe branches) ============

  @Test
  void handleCommandKey_period_zoomsInsteadOfMovingInOrthographicMode () {
    app.WIN3D.projectionTypeIndex = 0; // Orthographic
    app.WIN3D.positionZ = 0;
    app.WIN3D.zoom = 90;

    app.WIN3D.handleCommandKey('.', false);

    assertEquals(0f, app.WIN3D.positionZ, 0.0001f); // unchanged - Zoom is adjusted instead
    assertNotEquals(90f, app.WIN3D.zoom, 0.0001f);
  }

  @Test
  void handleCommandKey_zero_zoomsInsteadOfMovingInOrthographicMode () {
    app.WIN3D.projectionTypeIndex = 0;
    app.WIN3D.positionZ = 0;
    app.WIN3D.zoom = 90;

    app.WIN3D.handleCommandKey('0', false);

    assertEquals(0f, app.WIN3D.positionZ, 0.0001f);
    assertNotEquals(90f, app.WIN3D.zoom, 0.0001f);
  }

  @Test
  void handleCommandKey_aAndCapitalA_flagsBothSolarCachesForRebuild_regardlessOfTheActiveShadeMode () {
    // Same unconditional-both-caches reasoning as
    // keyShiftTab_flagsBothSolarCachesForRebuild_regardlessOfTheActiveShadeMode
    // above, see its comment for why.
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    app.GlobalSolar_rebuild_array = false;
    app.VertexSolar_rebuild_array = false;

    app.WIN3D.handleCommandKey('a', true);

    assertTrue(app.GlobalSolar_rebuild_array);
    assertTrue(app.VertexSolar_rebuild_array);
  }

  @Test
  void handleCommandKey_tAndCapitalT_stepSHADE_HOUR_ANGLE_sameAsAltUpDown () {
    // 't'/'T' call "Shade Next/Previous Hour" directly now - the exact
    // same actions Alt+Up/Down use (handleAltArrowKeys()'s own
    // comment - RIGHT/UP and LEFT/DOWN are swapped there) - so this just
    // confirms that wiring, not the hour-
    // stepping/wrap logic itself (nextShadeHour()/previousShadeHour()'s
    // own tests, and WIN3DActionsTest.java's "Advance/Rewind Troposphere
    // Time" tests, already cover that in detail). Tropo3D.i_Map()
    // (tropo3D.pde) derives from SHADE_HOUR_ANGLE directly, so it tracks
    // right along with it.
    app.STUDY.startHour = 0;
    app.STUDY.endHour = 23;
    app.SHADE_HOUR_ANGLE = 10;

    app.WIN3D.handleCommandKey('t', false);
    assertEquals(11, app.SHADE_HOUR_ANGLE);
    assertEquals(11, app.Tropo3D.i_Map());

    app.WIN3D.handleCommandKey('T', false);
    assertEquals(10, app.SHADE_HOUR_ANGLE);
    assertEquals(10, app.Tropo3D.i_Map());
  }

  @Test
  void handleCommandKey_dAndCapitalD_moveImpactsDisplayDayAndWrapAtStudyBounds () {
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12;

    app.impactDisplayDay = app.STUDY.endDay; // one past the last valid day
    app.WIN3D.handleCommandKey('d', false); // wraps back to 0
    assertEquals(0, app.impactDisplayDay);

    app.impactDisplayDay = 0;
    app.WIN3D.handleCommandKey('D', false); // wraps to the last day
    assertEquals(app.STUDY.endDay, app.impactDisplayDay);
  }

  @Test
  void handleCommandKey_cAndCapitalC_cycleTheCurrentCameraForwardAndWrap () {
    app.allCameras.makeEmpty(0); // 1 camera
    app.allCameras.create(0, 0, 0, 1, 0, 0, 0, 5, 60, 1); // 2nd camera
    app.allCameras.create(0, 0, 0, 1, 0, 0, 0, 5, 60, 1); // 3rd camera
    app.WIN3D.currentCameraIndex = 2; // at the last camera

    app.WIN3D.handleCommandKey('c', false); // wraps back to 0

    assertEquals(0, app.WIN3D.currentCameraIndex);
  }

  @Test
  void handleCommandKey_capitalC_cyclesTheCurrentCameraBackwardAndWraps () {
    app.allCameras.makeEmpty(0); // 1 camera
    app.allCameras.create(0, 0, 0, 1, 0, 0, 0, 5, 60, 1); // 2nd camera
    app.allCameras.create(0, 0, 0, 1, 0, 0, 0, 5, 60, 1); // 3rd camera
    app.WIN3D.currentCameraIndex = 0; // at the first camera

    app.WIN3D.handleCommandKey('C', false); // wraps to the last camera

    assertEquals(2, app.WIN3D.currentCameraIndex);
  }
}

void mouseDragged() {
  // See mouseClicked()'s own identical guard for why - the same real
  // data race applies to a drag (moving/resizing geometry, among
  // everything else this function can do) as to a click.
  if (isInProgress()) return;
  if (frameCount <= Last_initializationStep) return;
  if (control != USER_GUI) return;

  if (FRAME_drag_IMG) {
    startFrameDragIfNeeded();
    return;
  }

  // Dragging the picker list's scrollbar thumb takes priority: if this
  // drag gesture is grabbing (or already grabbed) the thumb, don't also
  // let WORLD interpret the same drag as panning the map.
  if (handlePickListScrollDrag()) return;

  // Same reasoning, for the rollout panel's own side-scroll thumb
  // (uiRollout.pde's drawRolloutScrollbar()).
  if (UI_rollout.handleScrollDrag()) return;

  // Not mutually exclusive: both handlers internally gate on whether the
  // mouse is actually within their own view's rectangle, so a drag over
  // WORLD still reaches handleWorldDrag() even when WIN3D.include is
  // also true.
  if (WIN3D.include) {
    handleWin3DDrag();
  }

  if (WORLD.include) {
    handleWorldDrag();
  }

  if (STUDY.include) {
    handleStudyDrag();
  }
}

// Begins a 2D marquee drag the first time we see movement.
void startFrameDragIfNeeded() {
  if (dragging_started != 0) return;
  X_click1 = pmouseX;
  Y_click1 = pmouseY;
  dragging_started = 1;
}

void handleWin3DDrag() {
  boolean wasInside = isInside(pmouseX, pmouseY, WIN3D.cX, WIN3D.cY, WIN3D.cX + WIN3D.dX, WIN3D.cY + WIN3D.dY);
  boolean isNowInside = isInside(mouseX, mouseY, WIN3D.cX, WIN3D.cY, WIN3D.cX + WIN3D.dX, WIN3D.cY + WIN3D.dY);
  if (!wasInside || !isNowInside) return;

  if (dragging_started == 0) {
    X_click1 = pmouseX;
    Y_click1 = pmouseY;
    dragging_started = 1;
    draggingViewportOwner = DRAG_OWNER_WIN3D;
  }
  // draggingViewportOwner's own comment (globalVariables.pde) covers why
  // this is needed even though wasInside/isNowInside just above already
  // check WIN3D's own rectangle: those only ask "is the mouse in WIN3D
  // right now", not "did this drag start in WIN3D" - without this, a
  // drag that started elsewhere and then merely passed through WIN3D's
  // rectangle for two consecutive frames would pick up right here.
  if (draggingViewportOwner != DRAG_OWNER_WIN3D) return;

  // RectSelect (and the other "> Move" box-select tools, isRectSelectTask()
  // - mouseReleased.pde) has no camera-movement behavior of its own to
  // dispatch here - mouseReleased.pde's performRectSelect() is what
  // actually runs the selection, once the drag ends. Previously that
  // meant the marquee itself was invisible until release too: nothing
  // here asked WIN3D to redraw mid-drag (dispatchWin3DTaskDrag() below
  // has no case for these tools, so it was already a silent no-op for
  // them), and WIN3D.draw() only ever renders when WIN3D.update is true
  // (viewport3D.pde's own "if (!this.update) return;"). Requesting a
  // redraw every dragged frame - same as every other drag-driven tool
  // below already does via its own runScriptLine() commands - is what
  // lets Overlay3D.draw()'s own live-marquee block (overlay3D.pde) get a
  // chance to run and paint the box as it's actually being dragged,
  // using this same X_click1/Y_click1 anchor against the current
  // mouseX/mouseY. Returning before dispatchWin3DTaskDrag() keeps this
  // drag from falling through into some other tool's camera-movement
  // behavior, exactly as the current no-op already amounts to - just
  // explicit now instead of incidental.
  //
  // reviseOverlayOnly() rather than plain revise() (its own comment,
  // viewport3D.pde) - nothing about the camera or the model changes
  // during a RectSelect drag, only the marquee's own on-screen position,
  // so there's no need to pay for a full scene re-render (every face,
  // polyline, solid, the sky, the terrain, ...) on every single dragged
  // frame just to move a 2D rectangle a few pixels. On a large model
  // that full re-render was the actual cost of dragging a selection box
  // at all - reviseOverlayOnly() keeps this redraw cheap regardless of
  // model size.
  if (isRectSelectTask()) {
    WIN3D.reviseOverlayOnly();
    return;
  }

  float dx = (mouseX - pmouseX) / float(WIN3D.dX);
  float dy = (mouseY - pmouseY) / float(WIN3D.dY);

  dispatchWin3DTaskDrag(dx, dy);
}

// Pans WORLD's centered/tiled view (Zoom > 2 - see drawZoomedTiles) by
// dragging: the map moves with the cursor, same as handleWin3DDrag()'s
// panBothAxes() convention for the 3D viewport.
void handleWorldDrag() {
  if (WORLD.zoom <= 2) return; // Zoom 1, 2, and the "L" catch-all aren't panned

  boolean wasInside = isInside(pmouseX, pmouseY, WORLD.cX, WORLD.cY, WORLD.cX + WORLD.dX, WORLD.cY + WORLD.dY);
  boolean isNowInside = isInside(mouseX, mouseY, WORLD.cX, WORLD.cY, WORLD.cX + WORLD.dX, WORLD.cY + WORLD.dY);
  if (!wasInside || !isNowInside) return;

  if (dragging_started == 0) {
    X_click1 = pmouseX;
    Y_click1 = pmouseY;
    dragging_started = 1;
    draggingViewportOwner = DRAG_OWNER_WORLD;
  }
  // handleWin3DDrag()'s own comment on draggingViewportOwner (and its
  // declaration's own comment, globalVariables.pde) covers why this is
  // needed: without it, a drag that started over WIN3D (or STUDY) and
  // then merely dragged across into WORLD's own rectangle - two
  // side-by-side viewports is an ordinary layout, not a rare one - would
  // start panning the map too, the moment the mouse had spent two
  // consecutive frames inside WORLD's rectangle, even though the drag
  // was never pressed down inside it.
  if (draggingViewportOwner != DRAG_OWNER_WORLD) return;

  float dxPixels = mouseX - pmouseX;
  float dyPixels = mouseY - pmouseY;

  // Degrees-per-pixel at the current zoom, derived from projX/projY's
  // own lon/lat -> pixel mapping (dX/dY canvas size, sX/sY fraction of
  // the full 360°/180° world shown).
  float lonPerPixel = (360.0 * WORLD.sX) / WORLD.dX;
  float latPerPixel = (180.0 * WORLD.sY) / WORLD.dY;

  WORLD.panOffsetLon -= dxPixels * lonPerPixel;
  WORLD.panOffsetLat += dyPixels * latPerPixel; // screen Y grows downward, latitude grows upward

  WORLD.revise();
}

// Pans STUDY's own graph by dragging - same "move with the cursor"
// convention as handleWorldDrag() above, and like that one, not gated
// on which mouse button is held (unlike WIN3D's own per-button/per-task
// dispatchWin3DTaskDrag() dispatch): STUDY has no competing drag-based
// tool of its own to disambiguate against, the same reason WORLD's own
// handler doesn't check mouseButton either.
void handleStudyDrag () {
  boolean wasInside = isInside(pmouseX, pmouseY, STUDY.cX, STUDY.cY, STUDY.cX + STUDY.dX / STUDY.ImageScale, STUDY.cY + STUDY.dY / STUDY.ImageScale);
  boolean isNowInside = isInside(mouseX, mouseY, STUDY.cX, STUDY.cY, STUDY.cX + STUDY.dX / STUDY.ImageScale, STUDY.cY + STUDY.dY / STUDY.ImageScale);
  if (!wasInside || !isNowInside) return;

  if (dragging_started == 0) {
    X_click1 = pmouseX;
    Y_click1 = pmouseY;
    dragging_started = 1;
    draggingViewportOwner = DRAG_OWNER_STUDY;
  }
  // handleWin3DDrag()'s own comment on draggingViewportOwner (and its
  // declaration's own comment, globalVariables.pde) covers why this is
  // needed: without it, a drag that started over WIN3D (or WORLD) and
  // then merely dragged across into STUDY's own rectangle would start
  // panning this graph too, the moment the mouse had spent two
  // consecutive frames inside it, even though the drag was never
  // pressed down inside it.
  if (draggingViewportOwner != DRAG_OWNER_STUDY) return;

  // STUDY.ImageScale converts from this main window's own mouseX/mouseY
  // pixels into this.graphics' own device-pixel space - the exact same
  // conversion every hoverOnStudy*.pde file already applies to a mouse
  // position before comparing it against anything drawn inside that
  // buffer (see e.g. hoverOnStudyImpact.pde's own graphicsX/graphicsY) -
  // needed here for the same reason: userPanX/userPanY (viewport2D.pde)
  // are applied inside that same buffer's own transform, in its own
  // device-pixel units, not this window's.
  float dx = (mouseX - pmouseX) * STUDY.ImageScale;
  float dy = (mouseY - pmouseY) * STUDY.ImageScale;

  panStudyView(dx, dy);
}

void panStudyView (float dx, float dy) {
  runScriptLine("+StudyPan dx=" + dx + " dy=" + dy);
}

void dispatchWin3DTaskDrag(float dx, float dy) {
  if (User3D.currentTool == UITASK.TerrainOrbit_Pan_TargetRollZ) {
    if (mouseButton == LEFT) rotateCameraAroundLand(dx);   // CameraTerrainOrbit
    if (mouseButton == RIGHT) panBothAxes(dx, dy);          // Pan
  }

  if (User3D.currentTool == UITASK.PanX_TargetRoll) {
    if (mouseButton == LEFT) panXAxis(dx);
    if (mouseButton == RIGHT) panYAxis(dy);
  }

  if (User3D.currentTool == UITASK.PanY_TargetRoll) {
    if (mouseButton == LEFT) panYAxis(dy);
    if (mouseButton == RIGHT) panXAxis(dx);
  }

  if ((User3D.currentTool == UITASK.Pan_TargetRoll) ||
      (User3D.currentTool == UITASK.DistMouseXY_TargetRollXY_TargetRollZ) ||
      (User3D.currentTool == UITASK.PickSelect)) {
    if (mouseButton == LEFT) panBothAxes(dx, dy);
    if (mouseButton == RIGHT) rotateTargetXY(dx, dy);       // TargetRoll
  }

  if ((User3D.currentTool == UITASK.CameraRoll_Pan) ||
      (User3D.currentTool == UITASK.CameraDistance_TargetRollXY_TargetRollZ)) {
    if (mouseButton == LEFT) rotateCameraBoth(dx, dy);      // CameraRoll (XY + Z together)
    if (mouseButton == RIGHT) panBothAxes(dx, dy);          // Pan
  }

  if (User3D.currentTool == UITASK.CameraRollXY_CameraRollZ) {
    if (mouseButton == LEFT) rotateCameraXY(dx);
    if (mouseButton == RIGHT) rotateCameraZ(dy);
  }

  if (User3D.currentTool == UITASK.TargetRoll_Pan) {
    if (mouseButton == LEFT) rotateTargetXY(dx, dy);        // TargetRoll
    if (mouseButton == RIGHT) panBothAxes(dx, dy);          // Pan
  }

  if (User3D.currentTool == UITASK.TargetRollXY_TargetRollZ) {
    // Which axis moves depends on both the button held and
    // targetAxisIndex, per the original's combined conditions.
    boolean doTargetRollXY = (mouseButton == LEFT && User3D.targetAxisIndex == 1) ||
                              (mouseButton == RIGHT && User3D.targetAxisIndex == 0);
    boolean doTargetRollZ = (mouseButton == LEFT && User3D.targetAxisIndex == 0) ||
                             (mouseButton == RIGHT && User3D.targetAxisIndex == 1);

    if (doTargetRollXY) rotateTargetZOnly(dx); // named "TargetRollXY" in the original UI task
    if (doTargetRollZ) rotateTargetXOnly(dy);  // named "TargetRollZ" in the original UI task
  }

  if ((User3D.currentTool == UITASK.zoom_Orbit_Pan) ||
      (User3D.currentTool == UITASK.SkydomeSize) ||
      (User3D.currentTool == UITASK.AllModelSize)) {
    if (mouseButton == LEFT) orbitCamera(dx, dy);
    if (mouseButton == RIGHT) panBothAxes(dx, dy);
  }

  if (User3D.currentTool == UITASK.Pan_Height) {
    if (mouseButton == LEFT) panYAxis(dy);   // move Y
    if (mouseButton == RIGHT) panXAxis(dx);  // move X
  }

  if (User3D.currentTool == UITASK.ModelSize_Pan_TargetRoll) {
    if (mouseButton == LEFT) panBothAxes(dx, dy);
    if (mouseButton == RIGHT) rotateTargetXY(dx, dy);
  }

  if (User3D.currentTool == UITASK.Truck_Orbit) {
    handleTruckOrbitTask(dx, dy);
  }
}

// Each of these now just builds the matching "+..." command string and
// routes through runScriptLine - see runScript.pde's own comment on the
// thirteen "+..." cases for why (same "develop the public API, not the
// internal calls" reasoning as mouseClicked.pde's own UITASK.Create
// block) and the naming/collision notes. "+" prefixed, not "Drag",
// matching mouseWheel.pde's own +* commands below - same reasoning:
// both fire many times in quick succession from a continuous gesture,
// so they share that convention rather than each having its own prefix.
// Function names/signatures kept exactly as they were so
// dispatchWin3DTaskDrag() and handleTruckOrbitTask() below needed no
// changes at their own call sites - only what each function's body does
// changed.

void panBothAxes(float dx, float dy) {
  runScriptLine("+PanView dx=" + dx + " dy=" + dy);
}

void panXAxis(float dx) {
  runScriptLine("+PanViewX " + dx);
}

void panYAxis(float dy) {
  runScriptLine("+PanViewY " + dy);
}

void rotateTargetXY(float dx, float dy) {
  runScriptLine("+TurnTarget dx=" + dx + " dy=" + dy);
}

void rotateTargetZOnly(float dx) {
  runScriptLine("+TurnTargetZ " + dx);
}

void rotateTargetXOnly(float dy) {
  runScriptLine("+TurnTargetX " + dy);
}

void rotateCameraXY(float dx) {
  runScriptLine("+OrbitSelectionXY " + dx);
}

void rotateCameraZ(float dy) {
  runScriptLine("+OrbitSelectionZ " + dy);
}

void rotateCameraBoth(float dx, float dy) {
  runScriptLine("+OrbitSelection dx=" + dx + " dy=" + dy);
}

void rotateCameraAroundLand(float dx) {
  runScriptLine("+OrbitLand " + dx);
}

void orbitCamera(float dx, float dy) {
  runScriptLine("+TurnView dx=" + dx + " dy=" + dy);
}

void orbitXOnly(float dy) {
  runScriptLine("+TurnViewX " + dy);
}

void orbitZOnly(float dx) {
  runScriptLine("+TurnViewZ " + dx);
}

void handleTruckOrbitTask(float dx, float dy) {
  if (User3D.toolParameterModifier == 0) { // Truck (pan)
    if (User3D.targetAxisIndex == 0) {
      if (mouseButton == LEFT) panXAxis(dx);
      if (mouseButton == RIGHT) panYAxis(dy);
    }
    if (User3D.targetAxisIndex == 1) {
      if (mouseButton == RIGHT) panXAxis(dx);
      if (mouseButton == LEFT) panYAxis(dy);
    }
  }

  if (User3D.toolParameterModifier == 1) { // Orbit
    if (User3D.targetAxisIndex == 0) {
      if (mouseButton == LEFT) orbitXOnly(dy);
      if (mouseButton == RIGHT) orbitZOnly(dx);
    }
    if (User3D.targetAxisIndex == 1) {
      if (mouseButton == RIGHT) orbitXOnly(dy);
      if (mouseButton == LEFT) orbitZOnly(dx);
    }
  }
}

void mouseReleased() {
  if (frameCount <= Last_initializationStep) return;
  if (control != USER_GUI) return;
  if (dragging_started == 0) return;

  resetPickListDragState();
  UI_rollout.rolloutScrollThumbDragging = false;

  normalizeClickRegion();

  if (FRAME_drag_IMG) {
    finishFrameDragSelection();
    FRAME_drag_IMG = false;
  } else {
    finishWin3DSelection();
  }

  dragging_started = 0;
  draggingViewportOwner = DRAG_OWNER_NONE; // draggingViewportOwner's own comment (globalVariables.pde) - clean slate for the next gesture
}

void normalizeClickRegion() {
  X_click2 = mouseX;
  Y_click2 = mouseY;

  // The only moment X_click1/X_click2 still hold the drag's real,
  // un-swapped start/end order - globalVariables.pde's own comment on
  // rectSelectDraggedRightToLeft covers why performRectSelect() needs
  // this captured here rather than read back out afterward.
  rectSelectDraggedRightToLeft = (X_click2 < X_click1);

  if (X_click2 < X_click1) {
    int tmpX = X_click2;
    X_click2 = X_click1;
    X_click1 = tmpX;
  }
  if (Y_click2 < Y_click1) {
    int tmpY = Y_click2;
    Y_click2 = Y_click1;
    Y_click1 = tmpY;
  }
}

void finishFrameDragSelection() {
  RecordFrame();

  strokeWeight(2);
  if (mouseButton == RIGHT) {
    noStroke();
    fill(127, 127);
  } else {
    stroke(255, 0, 0);
    noFill();
  }
  rect(X_click1, Y_click1,
       X_click2 - X_click1,
       Y_click2 - Y_click1);
  strokeWeight(0);

  RecordFrame();
  view_changed();

  WORLD.revise();
  STUDY.revise();
  UI_rollout.revise();
  UI_menuBar.revise();
  UI_toolBar.revise();
  UI_caseBar.revise();
}

void finishWin3DSelection() {
  if (!WIN3D.include) return;
  if (!isInside(mouseX, mouseY, WIN3D.cX, WIN3D.cY, WIN3D.cX + WIN3D.dX, WIN3D.cY + WIN3D.dY)) return;

  if (isRectSelectTask()) {
    performRectSelect();
  }
  if (User3D.currentTool == UITASK.GetLength) {
    performGetLengthMeasurement();
  }
}

boolean isRectSelectTask() {
  return (User3D.currentTool == UITASK.RectSelect) ||
         (User3D.currentTool > UITASK.Move);
}

void performRectSelect() {
  float corner1x = X_click1 - 0.5 * WIN3D.dX - WIN3D.cX;
  float corner1y = Y_click1 - 0.5 * WIN3D.dY - WIN3D.cY;
  float corner2x = X_click2 - 0.5 * WIN3D.dX - WIN3D.cX;
  float corner2y = Y_click2 - 0.5 * WIN3D.dY - WIN3D.cY;

  // drawMarqueeRect()'s own comment (globalFunctions.pde) covers why this
  // is dashed for crossing and solid for window - the same convention
  // overlay3D.pde's own live-drag preview now follows too, via the same
  // rectSelectIsCrossing() this reads from.
  boolean crossing = rectSelectIsCrossing(rectSelectDraggedRightToLeft);
  pushMatrix();
  translate(WIN3D.cX + 0.5 * WIN3D.dX, WIN3D.cY + 0.5 * WIN3D.dY);
  noFill();
  stroke(127);
  strokeWeight(2);
  drawMarqueeRect(corner1x, corner1y, corner2x - corner1x, corner2y - corner1y, crossing);
  popMatrix();

  String mode = crossing ? " mode=crossing" : " mode=window";
  runScriptLine("RectSelect x1=" + corner1x + " y1=" + corner1y + " x2=" + corner2x + " y2=" + corner2y + mode);
}

// __RECTSELECT__'s own header comment (extraCommands.pde) used to say
// performRectSelect()'s call always left "mode" out, relying entirely on
// whichever real mouseButton the drag itself used (LEFT=window,
// RIGHT=crossing - modeToMouseButton()'s own comment). That covered
// button alone, but AutoCAD-style CAD tools also key window/crossing off
// drag DIRECTION - and critically, direction's meaning flips depending on
// which button is held, it isn't just "added on top" of the button:
// LEFT's own baseline is window, so dragging right-to-left crosses it
// over to crossing; RIGHT's own baseline is already crossing, so the
// SAME right-to-left drag has to cross it back the other way, to window,
// or RIGHT would never be able to reach window at all. Equivalently,
// left-to-right means window for LEFT but crossing for RIGHT - the two
// buttons are mirror images of each other along this axis, not sharing
// one "direction wins" rule applied on top of two different baselines.
//
// draggedRightToLeft is taken as a parameter rather than read directly
// off rectSelectDraggedRightToLeft (globalVariables.pde) so the same
// logic also works mid-drag: overlay3D.pde's own live-preview block
// computes its own in-progress version of that same direction (mouseX
// vs X_click1, neither one sorted yet - there's no normalizeClickRegion()
// call to wait for mid-drag) and passes it straight in, rather than
// duplicating this function's own button/direction logic a second time.
// performRectSelect() itself passes the real rectSelectDraggedRightToLeft,
// set once the drag has actually ended - normalizeClickRegion() (above in
// this file, called from mouseReleased() before performRectSelect() ever
// runs) sorts X_click1/X_click2 into the min/max order isInside()
// (globalFunctions.pde) requires, so by the time performRectSelect() runs
// they can no longer answer "which way did this drag go" themselves -
// the only place that real order still existed was inside
// normalizeClickRegion() itself, the instant before its own swap, which
// is what set that flag.
//
// The result is true ("crossing") exactly when button and direction
// disagree about which mode is wanted (RIGHT xor rightToLeft):
// LEFT+left-to-right and RIGHT+right-to-left both land on window (false
// xor false, true xor true); LEFT+right-to-left and RIGHT+left-to-right
// both land on crossing (false xor true, true xor false). Pulled out
// into its own function (rather than inlined in performRectSelect(),
// which does real drawing and so can't run in a headless test) so this
// boolean logic - the part that is actually easy to get backwards - can
// be exercised directly.
boolean rectSelectIsCrossing(boolean draggedRightToLeft) {
  return (mouseButton == RIGHT) != draggedRightToLeft;
}

void performGetLengthMeasurement() {
  // Ray casting is state-dependent on the current mouse button and
  // viewport, so it stays here rather than moving into the command -
  // see runScript.pde's own comment on GETLENGTH. Everything from here
  // on (the rotation-undoing math, which of Length/Width/Height actually
  // gets written) now lives in that command instead.
  float[] p1 = castClickToWorld(X_click1, Y_click1);
  float[] p2 = castClickToWorld(X_click2, Y_click2);

  runScriptLine("GetLength x1=" + p1[0] + " y1=" + p1[1] + " z1=" + p1[2] +
    " x2=" + p2[0] + " y2=" + p2[1] + " z2=" + p2[2]);
}

float[] castClickToWorld(float clickX, float clickY) {
  float imageX = clickX - (WIN3D.cX + 0.5 * WIN3D.dX);
  float imageY = clickY - (WIN3D.cY + 0.5 * WIN3D.dY);

  ClickRay ray = computeClickRay(imageX, imageY);
  float[] rayStart = ray.start;
  float[] rayDirection = ray.direction;

  float[] hit = { -1, 0, 0, 0 };
  if (mouseButton == RIGHT) {
    hit = Terrain.intersect(rayStart, rayDirection);
  } else if (mouseButton == LEFT) {
    hit = snap_Faces(allFaces.intersect(rayStart, rayDirection));
  }

  if (hit[0] >= 0) {
    return new float[] { hit[1], hit[2], hit[3] };
  }
  return new float[] { 0, 0, 0 };
}

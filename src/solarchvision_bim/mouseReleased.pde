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

  pushMatrix();
  translate(WIN3D.cX + 0.5 * WIN3D.dX, WIN3D.cY + 0.5 * WIN3D.dY);
  noFill();
  stroke(127);
  strokeWeight(2);
  rect(corner1x, corner1y, corner2x - corner1x, corner2y - corner1y);
  popMatrix();

  // __RECTSELECT__'s own header comment (extraCommands.pde) used to say
  // this call always leaves "mode" out, relying entirely on whichever
  // real mouseButton the drag itself used (LEFT=window, RIGHT=crossing -
  // modeToMouseButton()'s own comment). That's a deliberate secondary
  // input, but on its own it's missing the one everybody actually
  // expects from AutoCAD-style CAD tools: dragging the rectangle from
  // right to left means "crossing" regardless of which button is held,
  // the same way dragging it left to right means "window" unless the
  // button itself already asked for crossing. X_click1/X_click2 can't
  // answer that here by this point - normalizeClickRegion() (just above
  // in this file, called from mouseReleased() before this function ever
  // runs) already sorted them into the min/max order isInside()
  // (globalFunctions.pde) requires, so X_click1 <= X_click2 always holds
  // by now whichever way the drag actually went. The only place that
  // real order still existed was inside normalizeClickRegion() itself,
  // the instant before its own swap - rectSelectDraggedRightToLeft
  // (globalVariables.pde) is what it captured there.
  String mode = rectSelectDraggedRightToLeft ? " mode=crossing" : "";
  runScriptLine("RectSelect x1=" + corner1x + " y1=" + corner1y + " x2=" + corner2x + " y2=" + corner2y + mode);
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

// "Preflight <command...>" - reports, as JSON, what a pure camera-
// movement command WOULD do to the current selection's vertices,
// without actually leaving the camera moved. Named after (and matching
// the JSON convention of) vendor/grib2_solarchvision's own
// printPreflightReport() (App.java): one compact JSONObject per
// println, via .format(-1) rather than the pretty-printed default
// .toString() - a header line, one line per selected vertex, then a
// summary line. See that function's own comment for the original
// convention this borrows.
//
// Example:
//   Preflight PanView dx=10 dy=0
//   {"command":"Preflight","target":"PanView dx:10 dy:0","projection":"perspective","selectionCount":3,"viewport":{"dX":1280,"dY":720},"generatedUtc":"2026-12-12T...Z"}
//   {"vertex":0,"world":[-15.0,-5.0,28.5],"before":{"imageX":12.3,"imageY":-45.6,"inFront":true,"inBounds":true},"after":{"imageX":112.3,"imageY":-45.6,"inFront":true,"inBounds":false}}
//   ...
//   {"summary":{"total":3,"inBoundsBefore":3,"inBoundsAfter":1,"newlyOutOfBounds":2,"newlyInBounds":0}}
// Error (no selection, unsupported target, nothing run):
//   {"error":"no selection"}
//
// Mechanics:
//   1. Snapshot every primitive (float/int/boolean/double/long) field
//      declared directly on WIN3D's class, via reflection - not a
//      hand-picked list. record_last3DViewport()/apply_currentCameraIndex()
//      (viewport3D.pde) already enumerate the "camera slot" fields by
//      hand for their own, different purpose, but a command Preflight
//      wraps is free to touch currentCameraIndex itself (confirmed:
//      UI_setTo_View_3DViewPoint(), behind the N.E./N.W./etc. preset-
//      view commands, does exactly that - it is not in that other
//      list) or any other WIN3D field, so reflecting over every field
//      here sidesteps ever needing a second hand-maintained list kept
//      in sync with the first.
//   2. Compute each selected vertex's current (real) image position
//      via WIN3D.calculate_Perspective_Internally() - this is "before".
//   3. Run the real sub-command through runScriptLine() - the exact
//      same entry point a person typing it themselves would hit. It
//      calls resolveAction()/allActions for multi-word phrases ("Dolly
//      to Fit Selection") and the parts[0] switch (runScript.pde) for
//      everything else, so Preflight can never compute a different
//      answer than the command would really produce - no parallel
//      camera-math implementation to keep in sync (the same lesson
//      get_SelectedWorldVertices() - select3D.pde - documents on its
//      own vertex-gathering side).
//   4. WIN3D.transform_3DViewport() to resync cameraX/Y/Z etc. from
//      whatever positionX/Y/Z/rotation/zoom the command just set -
//      normally this only happens once per render frame (renderFrame(),
//      viewport3D.pde), not synchronously after a single command
//      dispatch.
//   5. Compute "after" image positions for the same vertices - their
//      world positions don't change, only the camera did, so this
//      re-fetches no vertex data, just re-projects what step 2 already
//      gathered.
//   6. Restore every snapshotted field, then transform_3DViewport()
//      again, so the live camera ends up bit-identical to how it
//      started. Deliberately never calls record_last3DViewport() itself
//      anywhere in here - that would write the hypothetical state into
//      the saved camera slot, a real, lasting side effect this command
//      must not have.
//
// Scope: a fixed allowlist of pure camera-movement commands/actions,
// checked directly against every putAction()/switch-case body in this
// codebase at the time this was written to confirm each one only ever
// mutates WIN3D's own fields - nothing in Select3D, allFaces/allSolids/
// Terrain/allModel*Ds/allGroups, or any undo-relevant state (several of
// these commands' siblings elsewhere in the same files do touch those -
// e.g. "Select ..." changes the very selection Preflight reports on,
// and the Save*Graph actions write files). Anything not on this list
// reports {"error":"unsupported target: ..."} rather than risk a side
// effect this snapshot/restore can't undo. Extend PREFLIGHT_ALLOWED_
// SINGLE/PREFLIGHT_ALLOWED_PHRASES below only after the same check.
HashSet<String> PREFLIGHT_ALLOWED_SINGLE = new HashSet<String>(Arrays.asList(
  // runScript.pde switch cases - single-token/"+"-prefixed, parts[0]-matched
  "PAN", "PANX", "PANY", "ORBIT", "ORBITZ", "ORBITXY",
  "ZOOM", "+ZOOM", "DISTC", "DISTP", "DISTZ",
  "TRUCKX", "TRUCKY", "TRUCKZ",
  "LOOKDIR", "LOOKORG", "LOOKSEL", "LANDORBIT",
  "CAMERAROLL", "CAMERAROLLZ", "CAMERAROLLXY",
  "TARGETROLL", "TARGETROLLZ",
  "NORMALZOOM", "PERSPECTIVE", "ORTHOGRAPHIC",
  "FRONT", "BACK", "LEFT", "RIGHT", "TOP", "BOTTOM",
  "N.E.", "N.W.", "S.E.", "S.W.",
  "+PANVIEW", "+PANVIEWX", "+PANVIEWY",
  "+TURNVIEW", "+TURNVIEWX", "+TURNVIEWZ",
  "+ORBITLAND", "+ELEVATION",
  "+POSITIONX", "+POSITIONY", "+ROTATIONX", "+ROTATIONZ",
  "+TURNTARGET", "+TURNTARGETX", "+TURNTARGETZ",
  "+MOVETOWARDSSELECTION"
));

HashSet<String> PREFLIGHT_ALLOWED_PHRASES = new HashSet<String>(Arrays.asList(
  // actions.pde putAction() captions - full-line-matched, no arguments
  "DOLLY TO FIT SELECTION", "ZOOM TO FIT SELECTION", "LOOK AT SELECTION",
  "DOLLY AWAY FROM SELECTION", "DOLLY TOWARD SELECTION",
  "NUDGE CLOSER TO SELECTION", "NUDGE AWAY FROM SELECTION",
  "ORBIT UP AROUND SELECTION", "ORBIT DOWN AROUND SELECTION",
  "ORBIT LEFT AROUND SELECTION", "ORBIT RIGHT AROUND SELECTION",
  "ZOOM IN", "ZOOM OUT",
  "TURN VIEW LEFT", "TURN VIEW RIGHT", "TURN VIEW UP", "TURN VIEW DOWN",
  "PAN LEFT", "PAN RIGHT", "PAN FORWARD", "PAN BACKWARD",
  "NARROW FIELD OF VIEW", "WIDEN FIELD OF VIEW",
  "NEXT CAMERA", "PREVIOUS CAMERA"
));

boolean preflight_isAllowedTarget (String subLineUpper, String firstTokenUpper) {
  return PREFLIGHT_ALLOWED_SINGLE.contains(firstTokenUpper) ||
         PREFLIGHT_ALLOWED_PHRASES.contains(subLineUpper);
}

// All declared INSTANCE fields of WIN3D's own class whose type is a
// primitive (float/int/boolean/double/long) - reflected once per call
// rather than cached, since this is not a hot path (one Preflight
// command, not a per-frame cost). Excludes String/array/object fields
// deliberately: nothing camera-related on WIN3D is one of those
// (confirmed directly against its field declarations, viewport3D.pde),
// and skipping them avoids ever having to reason about whether copying
// a reference "restores" a mutable object's contents. Also excludes
// static fields (e.g. NAV_HOLD_SHADING_QUALITY_FACTOR, a static final
// constant) - the JVM refuses Field.set on a static final primitive
// even with setAccessible(true), and a static field isn't per-instance
// camera state to begin with.
Field[] preflight_WIN3D_primitiveFields () {
  Field[] all = WIN3D.getClass().getDeclaredFields();
  ArrayList<Field> kept = new ArrayList<Field>();
  for (Field f : all) {
    Class<?> t = f.getType();
    boolean isPrimitive = t == float.class || t == int.class || t == boolean.class || t == double.class || t == long.class;
    if (isPrimitive && !Modifier.isStatic(f.getModifiers())) {
      f.setAccessible(true);
      kept.add(f);
    }
  }
  return kept.toArray(new Field[0]);
}

HashMap<Field, Object> preflight_snapshotWIN3D (Field[] fields) {
  HashMap<Field, Object> snap = new HashMap<Field, Object>();
  try {
    for (Field f : fields) snap.put(f, f.get(WIN3D));
  }
  catch (IllegalAccessException e) {
    // Unreachable in practice (setAccessible(true) was just called on
    // every one of these fields above), but fail loudly rather than
    // silently return a partial/unusable snapshot if it ever is.
    throw new RuntimeException("Preflight: could not snapshot WIN3D." + e.getMessage(), e);
  }
  return snap;
}

void preflight_restoreWIN3D (HashMap<Field, Object> snap) {
  try {
    for (Field f : snap.keySet()) f.set(WIN3D, snap.get(f));
  }
  catch (IllegalAccessException e) {
    throw new RuntimeException("Preflight: could not restore WIN3D - camera may be left moved! " + e.getMessage(), e);
  }
}

// One vertex's projection, read straight off WIN3D's own, real
// projection math (calculate_Perspective_Internally, viewport3D.pde) -
// not a reimplementation. inBounds is against the real screen rectangle
// (WIN3D.dX/dY), not fitSelection_WorldPoints()'s own margin-shrunk
// version (FIT_SELECTION_MARGIN) - Preflight is answering "would this
// vertex actually be on screen", not "would it fit with breathing room
// to spare".
JSONObject preflight_projectVertex (float x, float y, float z) {
  float[] img = WIN3D.calculate_Perspective_Internally(x, y, z);
  boolean inFront = img[2] > 0;
  boolean inBounds = inFront && abs(img[0]) <= 0.5 * WIN3D.dX && abs(img[1]) <= 0.5 * WIN3D.dY;
  JSONObject o = new JSONObject();
  // imageX/imageY are only meaningful when inFront - behind the camera,
  // calculate_Perspective_Internally()'s own sentinel Image_Z makes them
  // undefined, and JSON (unlike Processing's float type) has no NaN to
  // put there instead, so they're left out of the object entirely
  // rather than reported as some arbitrary finite number.
  if (inFront) {
    o.setFloat("imageX", img[0]);
    o.setFloat("imageY", img[1]);
  }
  o.setBoolean("inFront", inFront);
  o.setBoolean("inBounds", inBounds);
  return o;
}

String __PREFLIGHT__ (String[] parts) {
  String hint = "";

  if (parts.length < 2) {
    hint = "+Preflight <command...>";
    return hint;
  }

  String subLine = String.join(" ", Arrays.copyOfRange(parts, 1, parts.length));
  String subLineUpper = subLine.toUpperCase();
  String firstTokenUpper = parts[1].toUpperCase();

  if (!preflight_isAllowedTarget(subLineUpper, firstTokenUpper)) {
    JSONObject error = new JSONObject();
    error.setString("error", "unsupported target: " + subLine);
    println(error.format(-1));
    return hint;
  }

  if (!Select3D.hasSelection()) {
    JSONObject error = new JSONObject();
    error.setString("error", "no selection");
    println(error.format(-1));
    return hint;
  }

  Field[] fields = preflight_WIN3D_primitiveFields();
  HashMap<Field, Object> snapshot = preflight_snapshotWIN3D(fields);

  try {
    float[][] worldVertices = Select3D.get_SelectedWorldVertices();

    // Resync derived fields (cameraX/Y/Z, cameraFieldOfView, ...) from
    // whatever positionX/Y/Z/rotation/zoom/currentCameraIndex currently
    // hold, before reading "before" - normally a no-op (renderFrame()
    // already does this every frame, so these are already in sync by
    // the time any command runs), but makes "before" correct even if
    // something upstream changed camera fields without yet rendering a
    // frame, rather than silently projecting off stale derived state.
    WIN3D.transform_3DViewport();

    JSONObject[] before = new JSONObject[worldVertices.length];
    for (int i = 0; i < worldVertices.length; i++) {
      before[i] = preflight_projectVertex(worldVertices[i][0], worldVertices[i][1], worldVertices[i][2]);
    }

    runScriptLine(subLine);
    WIN3D.transform_3DViewport();

    JSONObject[] after = new JSONObject[worldVertices.length];
    for (int i = 0; i < worldVertices.length; i++) {
      after[i] = preflight_projectVertex(worldVertices[i][0], worldVertices[i][1], worldVertices[i][2]);
    }

    JSONObject header = new JSONObject();
    header.setString("command", "Preflight");
    header.setString("target", subLine);
    header.setString("projection", WIN3D.projectionTypeIndex == 1 ? "perspective" : "orthographic");
    header.setInt("selectionCount", worldVertices.length);
    JSONObject viewport = new JSONObject();
    viewport.setInt("dX", WIN3D.dX);
    viewport.setInt("dY", WIN3D.dY);
    header.setJSONObject("viewport", viewport);
    header.setString("generatedUtc", Instant.now().toString());
    println(header.format(-1));

    int inBoundsBefore = 0, inBoundsAfter = 0, newlyOutOfBounds = 0, newlyInBounds = 0;
    for (int i = 0; i < worldVertices.length; i++) {
      boolean b = before[i].getBoolean("inBounds");
      boolean a = after[i].getBoolean("inBounds");
      if (b) inBoundsBefore++;
      if (a) inBoundsAfter++;
      if (b && !a) newlyOutOfBounds++;
      if (!b && a) newlyInBounds++;

      JSONObject line = new JSONObject();
      line.setInt("vertex", i);
      JSONArray world = new JSONArray();
      world.append(worldVertices[i][0]);
      world.append(worldVertices[i][1]);
      world.append(worldVertices[i][2]);
      line.setJSONArray("world", world);
      line.setJSONObject("before", before[i]);
      line.setJSONObject("after", after[i]);
      println(line.format(-1));
    }

    JSONObject summary = new JSONObject();
    JSONObject summaryBody = new JSONObject();
    summaryBody.setInt("total", worldVertices.length);
    summaryBody.setInt("inBoundsBefore", inBoundsBefore);
    summaryBody.setInt("inBoundsAfter", inBoundsAfter);
    summaryBody.setInt("newlyOutOfBounds", newlyOutOfBounds);
    summaryBody.setInt("newlyInBounds", newlyInBounds);
    summary.setJSONObject("summary", summaryBody);
    println(summary.format(-1));
  }
  finally {
    // Always restored, even if the sub-command (or anything above)
    // throws - an Inspect/Preflight command must never leave the real
    // camera moved, whatever else goes wrong while reporting on it.
    preflight_restoreWIN3D(snapshot);
    WIN3D.transform_3DViewport();
  }

  return hint;
}

// Menu items only ever need a plain, argument-less trigger (Runnable).
// Commands typed on the command line (runScript.pde) may also come with
// one or more arguments (e.g. "start_day 15"), so allActions is keyed by
// lowercase command/caption and stores an Action: a Runnable that also
// accepts the full, space-split command line (args[0] is the command
// itself, args[1..] are its parameters).
interface Action {
  void run(String[] args);
}

// Getter/setter pair used to plug an existing numeric field (e.g.
// TIME.day) into a generic, reusable spinner-style command action.
interface FloatGetter {
  float get();
}

interface FloatSetter {
  void set(float v);
}

// double counterparts of FloatGetter/FloatSetter, for putValueActionDouble
// (below) alone - the one place (valueModifier.pde's Location Latitude/
// Longitude, backing the "location_latitude"/"location_longitude"
// command-line actions) that needs to read/write a double field without
// narrowing it to float first. See xmlHelpers.pde's XML_setLatLon header
// comment for why those two fields are double at all, and uiRollout.
// pde's SpinnerDouble for the GUI-spinner side of the same fix.
interface DoubleGetter {
  double get();
}

interface DoubleSetter {
  void set(double v);
}

// Follow-up work to run right after a spinner-style command actually
// changes a field's value. Receives the value before and after the
// change, since a few fields (e.g. Select3D.position) apply a delta
// between the two rather than the new value on its own.
interface OnChange {
  void run(float oldValue, float newValue);
}

HashMap<String, Action> allActions;

// Normalizes a name/caption into a command key: lowercase, and spaces
// become underscores (so a multi-word caption becomes one command-line
// token, e.g. "Start day" -> "start_day", "3D-select.rotationVectorIndex" ->
// "3d-select.rotvector"). Nothing else about the text is changed - dots,
// dashes, digits are all left as they are - so any existing field name or
// caption can be passed to putAction as-is and used the same way on the
// command line.
private String normalizeActionKey(String s) {
  return s.toLowerCase().replace(' ', '_');
}

void echoAction(String command, String[] args) {
  if(logLevel <= LOGLEVEL_DISABLED) return;

  StringBuilder line = new StringBuilder(ACTION_HEAD);
  line.append(command);
  for (int i = 1; i < args.length; i++) {
    line.append(" ").append(args[i]);
  }
  displayDirective(line.toString());
}

void echoAction(String command) {
  if(logLevel <= LOGLEVEL_DISABLED) return;
  displayDirective(ACTION_HEAD + command);
}

private void putAction(String s, Runnable fn) {
    String key = normalizeActionKey(s);
    allActions.put(key, (args) -> {
      echoAction(key);
      fn.run(); // ignore any args
    });

    // Also support commands with space in their names
    String withSpace = s.toLowerCase();
    if(!withSpace.equals(key)) {
        allActions.put(withSpace, (args) -> {
          echoAction(withSpace);
          fn.run(); // ignore any args
        });
    }
}

private void putAction(String s, Action fn) {
    String key = normalizeActionKey(s);
    allActions.put(key, (args) -> {
      echoAction(key, args);
      fn.run(args);
    });

    // Also support commands with space in their names
    String withSpace = s.toLowerCase();
    if(!withSpace.equals(key)) {
        allActions.put(withSpace, (args) -> {
          echoAction(withSpace, args);
          fn.run(args);
        });
    }
}

// Calls a putAction-registered action directly - the echoAction(...) a
// normal lookup already wraps it in still fires (one "[Action]: name"
// line, same as always), but runScriptLine's own string-transform and
// switch-case lookup are skipped entirely. For a caller that already
// knows the exact action name at compile time (uiToolBar.pde's own
// performAction, mainly) and doesn't need runScriptLine's broader
// dispatch (command names, bypassAllActionsFor, etc.), going through
// runScriptLine("CameraRollXY") only to have that command's own no-args
// branch call this exact same action internally is wasted work, and
// doubles the log output ("(Command): CameraRollXY" followed by
// "[Action]: camerarollxy") for no benefit. Only ever call this with a
// name actually registered via putAction - unlike runScriptLine, there
// is no switch-case fallback and no UnrecognizedCommand hint if it
// isn't.
void callAction(String name) {
  allActions.get(name.toLowerCase()).run(new String[]{name});
}

// Shared by putValueAction (below) and _Spinner (uiRollout.pde): revise
// the views a spinner-style field's update1/update2/update3 flags say
// should refresh when its value actually changes.
void reviseByUpdateFlags(int update1, int update2, int update3) {
  if (update1 != 0) {
    UI_caseBar.revise();
    UI_rollout.revise();
    STUDY.revise();
  }

  if (update2 != 0) {
    UI_rollout.revise();
    WIN3D.revise();
  }

  if (update3 != 0) {
    UI_rollout.revise();
    WORLD.revise();
  }
}

// Registers a command-line-callable action that sets a bounded numeric
// field's value: validate the new value is within range, round it the
// same way this.Spinner(...) does (funcs.roundTo), apply it only if it
// actually changed, and then revise the same views a spinner's
// update1/update2/update3 flags would have revised (STUDY, WIN3D, WORLD).
// This is the same validate/round/apply/revise logic UI_rollout.draw()'s
// this.Spinner(...) calls use, just reachable outside the draw() loop too.
//
// This is the core (min/max evaluated fresh on every call, via getters):
// some fields' min/max come from other fields that can change during a
// session (e.g. a loaded project's climate-year range, camera count, or
// palette size), so baking them in once at registration time would go
// stale. The plain-float overloads below are for the (much more common)
// case of fixed bounds and just wrap a fixed value in a getter.
//
// name       : command-line keyword (e.g. "start_day"), also used in messages.
// getter     : reads the current value of the backing field.
// setter     : writes the new (rounded) value to the backing field.
// minGetter/maxGetter/step : same meaning as the Spinner's min_v/max_v/stp_v,
//                            but min/max are read fresh on every invocation.
// update1/update2/update3 : same meaning as the Spinner's update1/update2/update3
//                            (non-zero revises STUDY, WIN3D, WORLD respectively).
// onChanged  : optional (may be null). Some fields (e.g. TIME.day/month/year)
//              need extra derived-state work beyond a simple revise() when
//              changed interactively - see applyRolloutUpdate.pde, which
//              normally does this work once per frame by diffing the field's
//              value before/after UI_rollout.draw(). A command-line change
//              happens outside that per-frame diff window, so it would never
//              be picked up there; onChanged lets us run that same
//              field-specific follow-up work immediately instead.
void putValueAction(String name, FloatGetter getter, FloatSetter setter, FloatGetter minGetter, FloatGetter maxGetter, float step, int update1, int update2, int update3, OnChange onChanged) {
  putAction(name, (args) -> {
    float min_v = minGetter.get();
    float max_v = maxGetter.get();

    if (args.length < 2) {
      printError(name + " " + nf(min_v, 0, 0) + ".." + nf(max_v, 0, 0));
      return;
    }

    float requested;
    try {
      requested = Float.parseFloat(args[1]);
    }
    catch (Exception ex) {
      printError("Invalid value for " + name + ": " + args[1]);
      return;
    }

    if ((requested < min_v) || (requested > max_v)) {
      printError(name + " must be between " + nf(min_v, 0, 0) + " and " + nf(max_v, 0, 0));
      return;
    }

    float newValue = funcs.roundTo(requested, step);
    float oldValue = getter.get();

    if (newValue != oldValue) {
      setter.set(newValue);

      if (onChanged != null) onChanged.run(oldValue, newValue);

      reviseByUpdateFlags(update1, update2, update3);
    }
  });
}

// Convenience overload for dynamic-bound fields that don't need any
// extra follow-up work beyond the update1/update2/update3 revise() calls.
void putValueAction(String name, FloatGetter getter, FloatSetter setter, FloatGetter minGetter, FloatGetter maxGetter, float step, int update1, int update2, int update3) {
  putValueAction(name, getter, setter, minGetter, maxGetter, step, update1, update2, update3, null);
}

// Convenience overloads for the common case of fixed, constant bounds.
void putValueAction(String name, FloatGetter getter, FloatSetter setter, float min_v, float max_v, float step, int update1, int update2, int update3, OnChange onChanged) {
  putValueAction(name, getter, setter, () -> min_v, () -> max_v, step, update1, update2, update3, onChanged);
}

void putValueAction(String name, FloatGetter getter, FloatSetter setter, float min_v, float max_v, float step, int update1, int update2, int update3) {
  putValueAction(name, getter, setter, () -> min_v, () -> max_v, step, update1, update2, update3, null);
}

// double counterpart of putValueAction's own fixed-bounds overload
// (above), for Location Latitude/Longitude alone - same validate/round/
// apply/revise shape, just without ever narrowing the typed value or
// the backing field to float along the way. funcs.roundTo(double,double)
// (functions.pde) is the double overload added alongside this; no
// OnChange support here since neither current caller (valueModifier.pde)
// needs one - add it the same way putValueAction's own onChanged
// parameter works if a future double field does.
void putValueActionDouble(String name, DoubleGetter getter, DoubleSetter setter, double min_v, double max_v, double step, int update1, int update2, int update3) {
  putAction(name, (args) -> {
    if (args.length < 2) {
      printError(name + " " + nf((float) min_v, 0, 0) + ".." + nf((float) max_v, 0, 0));
      return;
    }

    double requested;
    try {
      requested = Double.parseDouble(args[1]);
    }
    catch (Exception ex) {
      printError("Invalid value for " + name + ": " + args[1]);
      return;
    }

    if ((requested < min_v) || (requested > max_v)) {
      printError(name + " must be between " + nf((float) min_v, 0, 0) + " and " + nf((float) max_v, 0, 0));
      return;
    }

    double newValue = funcs.roundTo(requested, step);
    double oldValue = getter.get();

    if (newValue != oldValue) {
      setter.set(newValue);
      reviseByUpdateFlags(update1, update2, update3);
    }
  });
}

// putValueAction (above)'s own counterpart for a PER-ENTITY typed field -
// Properties/Modify Selected's own fields (uiRollout.pde's
// drawPropertiesModifySelectedTab(), IntFieldGetter/IntFieldSetter/
// FloatFieldGetter/FloatFieldSetter) rather than one fixed global
// setting. putValueAction always has exactly one target to read/write;
// here the target is "whichever entities are currently selected",
// resolved fresh on every invocation via currentExtraParamsSelectionList()
// - never baked in at registration time, same reasoning putValueAction's
// own getter/setter are called fresh rather than captured once.
//
// gettersByCategory/settersByCategory are keyed by category
// (extraParamsSelection.pde's own category strings - "face", "model1d",
// etc.) rather than a single fixed getter/setter, because a few fields
// (Material/Tessellation/Layer/Weight) are shared verbatim by more than
// one category (Face and Polyline) - same as "Change Layer"/"Assign
// Layer" already dispatch generically across whichever of those is
// selected/clicked (edit3D.pde). Most fields only ever populate one
// entry in each map - see the single-category convenience overload just
// below for that common case.
//
// Semantics mirror Modify Selected's own Spinner rows exactly (same
// "always absolute, one shared undo step" rule drawExtraParamsBulkEditPanel()
// established first): the WHOLE current selection must share one
// category (one of the keys in these maps) or this reports an error and
// does nothing - there's no per-entity delta here any more than there is
// in the rollout panel's own Spinner. `afterAllWrites`, when non-null,
// runs once after every entity is written (Solid Power's/Section
// Resolution's own allSolidImpacts.calculate_ImpactOnSections() refresh) -
// a PER-entity side effect (Camera's WIN3D re-sync) belongs inside the
// setter lambda itself instead, exactly as it does in
// modifySelectedIntField()/modifySelectedFloatField() (uiRollout.pde).
void putSelectedIntValueAction(String name, HashMap<String, IntFieldGetter> gettersByCategory, HashMap<String, IntFieldSetter> settersByCategory, int min_v, int max_v, int stp_v, Runnable afterAllWrites) {
  putAction(name, (args) -> {
    ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();
    if (list.size() == 0) {
      printError(name + ": select one or more entities first.");
      return;
    }

    String category = list.get(0).category;
    ArrayList<Integer> indices = new ArrayList<Integer>();
    for (ExtraParamsSelectionTarget t : list) {
      if (!t.category.equals(category)) {
        printError(name + ": select entities of a single category.");
        return;
      }
      indices.add(t.index);
    }

    IntFieldGetter getter = gettersByCategory.get(category);
    IntFieldSetter setter = settersByCategory.get(category);
    if (getter == null || setter == null) {
      printError(name + " does not apply to this entity's category.");
      return;
    }

    if (args.length < 2) {
      printError(name + " " + min_v + ".." + max_v);
      return;
    }

    int requested;
    try {
      requested = Integer.parseInt(args[1]);
    }
    catch (Exception ex) {
      printError("Invalid value for " + name + ": " + args[1]);
      return;
    }

    if ((requested < min_v) || (requested > max_v)) {
      printError(name + " must be between " + min_v + " and " + max_v);
      return;
    }

    boolean changed = false;
    for (int idx : indices) { if (getter.get(idx) != requested) { changed = true; break; } }

    if (changed) {
      beginScene3DChange();
      for (int idx : indices) setter.set(idx, requested);
      if (afterAllWrites != null) afterAllWrites.run();
      endScene3DChange();
      UI_rollout.revise();
    }
  });
}

// Convenience overload for the common case (most fields) of exactly one
// applicable category.
void putSelectedIntValueAction(String name, String category, IntFieldGetter getter, IntFieldSetter setter, int min_v, int max_v, int stp_v) {
  putSelectedIntValueAction(name, category, getter, setter, min_v, max_v, stp_v, null);
}

void putSelectedIntValueAction(String name, String category, IntFieldGetter getter, IntFieldSetter setter, int min_v, int max_v, int stp_v, Runnable afterAllWrites) {
  HashMap<String, IntFieldGetter> g = new HashMap<String, IntFieldGetter>();
  g.put(category, getter);
  HashMap<String, IntFieldSetter> s = new HashMap<String, IntFieldSetter>();
  s.put(category, setter);
  putSelectedIntValueAction(name, g, s, min_v, max_v, stp_v, afterAllWrites);
}

// Same as putSelectedIntValueAction(...) above, but for a float field.
void putSelectedFloatValueAction(String name, HashMap<String, FloatFieldGetter> gettersByCategory, HashMap<String, FloatFieldSetter> settersByCategory, float min_v, float max_v, float stp_v, Runnable afterAllWrites) {
  putAction(name, (args) -> {
    ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();
    if (list.size() == 0) {
      printError(name + ": select one or more entities first.");
      return;
    }

    String category = list.get(0).category;
    ArrayList<Integer> indices = new ArrayList<Integer>();
    for (ExtraParamsSelectionTarget t : list) {
      if (!t.category.equals(category)) {
        printError(name + ": select entities of a single category.");
        return;
      }
      indices.add(t.index);
    }

    FloatFieldGetter getter = gettersByCategory.get(category);
    FloatFieldSetter setter = settersByCategory.get(category);
    if (getter == null || setter == null) {
      printError(name + " does not apply to this entity's category.");
      return;
    }

    if (args.length < 2) {
      printError(name + " " + nf(min_v, 0, 0) + ".." + nf(max_v, 0, 0));
      return;
    }

    float requested;
    try {
      requested = Float.parseFloat(args[1]);
    }
    catch (Exception ex) {
      printError("Invalid value for " + name + ": " + args[1]);
      return;
    }

    if ((requested < min_v) || (requested > max_v)) {
      printError(name + " must be between " + nf(min_v, 0, 0) + " and " + nf(max_v, 0, 0));
      return;
    }

    float newValue = funcs.roundTo(requested, stp_v);

    boolean changed = false;
    for (int idx : indices) { if (getter.get(idx) != newValue) { changed = true; break; } }

    if (changed) {
      beginScene3DChange();
      for (int idx : indices) setter.set(idx, newValue);
      if (afterAllWrites != null) afterAllWrites.run();
      endScene3DChange();
      UI_rollout.revise();
    }
  });
}

void putSelectedFloatValueAction(String name, String category, FloatFieldGetter getter, FloatFieldSetter setter, float min_v, float max_v, float stp_v) {
  putSelectedFloatValueAction(name, category, getter, setter, min_v, max_v, stp_v, null);
}

void putSelectedFloatValueAction(String name, String category, FloatFieldGetter getter, FloatFieldSetter setter, float min_v, float max_v, float stp_v, Runnable afterAllWrites) {
  HashMap<String, FloatFieldGetter> g = new HashMap<String, FloatFieldGetter>();
  g.put(category, getter);
  HashMap<String, FloatFieldSetter> s = new HashMap<String, FloatFieldSetter>();
  s.put(category, setter);
  putSelectedFloatValueAction(name, g, s, min_v, max_v, stp_v, afterAllWrites);
}

String[] menuItems;

void build_allActions() {
  allActions = new HashMap<String, Action>();

  // populateLayerMenu() still has to run - it builds the Layer
  // dropdown's own display list and caches it onto UI_menuBar.Items -
  // but every name in that list turns out to be a fixed, compile-time
  // literal, not something read from a project at runtime (layers.pde's
  // allLayers[] is a plain hardcoded array, never reassigned anywhere;
  // only the loaded weather data's own VALUES vary per project, never
  // the 18 layer NAMES themselves) - so, like the 11 "developed layer"
  // options just below, each is registered individually here as its own
  // literal putAction(...) call instead of being looped over out of
  // menuItems' contents.
  menuItems = UI_menuBar.populateLayerMenu();

  // The 18 real weather-data layers (layers.pde's allLayers[], every
  // entry except the LAYER_developed placeholder handled by the
  // "developed layer" options below). Each LAYER's own .id (assigned
  // once, in declaration order, by its constructor) is exactly the
  // index changeCurrentLayerTo() expects.
  putAction("Ceiling Height", () -> {
    changeCurrentLayerTo(LAYER_ceilingsky.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Total Cloud Cover", () -> {
    changeCurrentLayerTo(LAYER_cloudcover.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Wind Direction", () -> {
    changeCurrentLayerTo(LAYER_winddir.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Wind Speed", () -> {
    changeCurrentLayerTo(LAYER_windspd.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Mean Sea Level Pressure", () -> {
    changeCurrentLayerTo(LAYER_pressure.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Air Temperature", () -> {
    changeCurrentLayerTo(LAYER_drybulb.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Relative Humidity", () -> {
    changeCurrentLayerTo(LAYER_relhum.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Direct Normal Radiation", () -> {
    changeCurrentLayerTo(LAYER_dirnorrad.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Diffuse Horizontal Radiation", () -> {
    changeCurrentLayerTo(LAYER_difhorrad.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Global Horizontal Radiation", () -> {
    changeCurrentLayerTo(LAYER_glohorrad.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Direct Normal Effect", () -> {
    changeCurrentLayerTo(LAYER_direffect.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Diffuse Normal Effect", () -> {
    changeCurrentLayerTo(LAYER_difeffect.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Accumulated Precipitation", () -> {
    changeCurrentLayerTo(LAYER_precipitation.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Accumulated Rain", () -> {
    changeCurrentLayerTo(LAYER_rainaccum.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Accumulated Snow", () -> {
    changeCurrentLayerTo(LAYER_snowaccum.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Accumulated Freezing Rain", () -> {
    changeCurrentLayerTo(LAYER_freezingrainaccum.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Accumulated Ice Pellets", () -> {
    changeCurrentLayerTo(LAYER_icepelletsaccum.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });
  putAction("Surface Visibility", () -> {
    changeCurrentLayerTo(LAYER_visibility.id);
    developLayerId = currentLayerId;
    STUDY.revise();
  });

  // The 11 "developed layer" options, likewise fixed - the same 11
  // literal names populateLayerMenu() lists after the divider for
  // display/navigation in the dropdown (and command/commands.json
  // documents under "Input and post-processed data layers"). Each is
  // registered individually here as its own literal putAction(...) call
  // - the same shape as any other menu action - using its named DEV_*
  // constant directly instead of recomputing an index into menuItems.
  // This also means
  // scripts/extract_command_names.py's existing putAction(...) pattern
  // picks all 11 up with no extractor change needed.
  putAction("Wind power", () -> {
    developLayerOption = DEV_WindPower;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on solar tracker", () -> {
    developLayerOption = DEV_RadiationOnTracker;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on surface with inclination", () -> {
    developLayerOption = DEV_RadiationOnSurface;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on South surface", () -> {
    developLayerOption = DEV_RadiationOnSouth;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on East surface", () -> {
    developLayerOption = DEV_RadiationOnEast;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on North surface", () -> {
    developLayerOption = DEV_RadiationOnNorth;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on West surface", () -> {
    developLayerOption = DEV_RadiationOnWest;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on S.E. surface", () -> {
    developLayerOption = DEV_RadiationOnSE;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on N.E. surface", () -> {
    developLayerOption = DEV_RadiationOnNE;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on N.W. surface", () -> {
    developLayerOption = DEV_RadiationOnNW;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });
  putAction("Radiation on S.W. surface", () -> {
    developLayerOption = DEV_RadiationOnSW;
    postProcess_developDATA(currentDataSource);
    changeCurrentLayerTo(LAYER_developed.id);
    STUDY.revise();
  });

  // "^<Parent>" opens that top-level menu's dropdown, the same way
  // clicking its tab would (UI_menuBar.openParentMenu(), uiMenuBar.pde).
  // Read directly off UI_menuBar.Items (built by buildMenuItems(), just
  // populated for "Layer" above) rather than keeping a second, separate
  // list of parent names here - adding, removing, or renaming a parent
  // in buildMenuItems() is then the only place that needs to change; this
  // loop picks it up automatically. Lets each menu's dropdown rendering
  // be driven and checked by an image test without a mouse; no test is
  // added here, just the action itself.
  for (String[] menu : UI_menuBar.Items) {
    String parentName = menu[0];
    putAction("^" + parentName, () -> {
      UI_menuBar.openParentMenu(parentName);
    });
  }

  putAction("SOLARCHVISION-BIM6D", () -> {
    link("https://www.dropbox.com/scl/fi/vyfqllzj7hnb3rhvpnwus/BatimentDurable_MojtabaSamimi_20171123.pdf?rlkey=lzpoqyu59vp8wb4qidqtradaw&e=1");
  });

  putAction("Designed & developed by", () -> {
    link("https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8");
  });

  putAction("Mojtaba Samimi", () -> {
    link("https://www.linkedin.com/in/mojtaba-samimi-06178840/");
  });

  putAction("www.solarchvision.com", () -> {
    link("https://solarchvision.com/");
  });

  // Ctrl+Z / Ctrl+Y (solarchvision_bim.pde's keyPressed()) route here,
  // same as every other keyboard-triggered command, so Undo/Redo are
  // also reachable from the command line.
  putAction("Undo Scene3D Change", () -> {
    undoScene3DChange();
  });

  putAction("Redo Scene3D Change", () -> {
    redoScene3DChange();
  });

  // Ctrl+Shift+Z / Ctrl+Shift+Y - Viewport3D's own undo/redo
  // (undoRedoViewport3D.pde), a separate history from the two above:
  // these move WIN3D's camera/view back and forth and never touch the
  // model, the same way the two above move the model and never touch
  // WIN3D.
  putAction("Undo Viewport3D Change", () -> {
    undoViewport3DChange();
  });

  putAction("Redo Viewport3D Change", () -> {
    redoViewport3DChange();
  });

  // Menu-only for now (Tools menu, uiMenuBar.pde's own Items array) -
  // undoRedoStation.pde's own history, a third one independent of the
  // two above: these move STATION (location/climate-station data) back
  // and forth and never touch the model or the viewport.
  putAction("Undo Station Change", () -> {
    undoStationChange();
  });

  putAction("Redo Station Change", () -> {
    redoStationChange();
  });

  // Menu-only (Tools menu, uiMenuBar.pde's own Items array) -
  // undoRedoViewport2D.pde's own history, a fourth one independent of
  // the three above: these move STUDY (the 2D/time-series viewport's
  // own settings) back and forth and never touch the model, WIN3D or
  // STATION.
  putAction("Undo Viewport2D Change", () -> {
    undoViewport2DChange();
  });

  putAction("Redo Viewport2D Change", () -> {
    redoViewport2DChange();
  });

  putAction("New", () -> {
    selectFile_New();
  });

  putAction("Save", () -> {
    saveProject(Folder_Project + "/" + ProjectName + ".xml");
  });

  putAction("Hold", () -> {
    holdProject();
  });

  putAction("Fetch", () -> {
    fetchProject();
  });

  putAction("Open", () -> {
    selectFile_Open();
  });

  putAction("Save As", () -> {
    selectFile_SaveAs();
  });

  putAction("Import OBJ", () -> {
    selectFile_ImportObj();
  });

  putAction("Import IFC", () -> {
    selectFile_ImportIfc();
  });

  putAction("Import gbXML", () -> {
    selectFile_ImportGbxml();
  });

  putAction("Import GeoJSON", () -> {
    selectFile_ImportGeojson();
  });

  putAction("Import GLB", () -> {
    selectFile_ImportGlb();
  });

  putAction("Import STL", () -> {
    selectFile_ImportStl();
  });

  putAction("Import TopoJSON", () -> {
    selectFile_ImportTopojson();
  });

  putAction("Import KML", () -> {
    selectFile_ImportKml();
  });

  putAction("Import CityGML", () -> {
    selectFile_ImportCitygml();
  });

  putAction("Import Shapefile", () -> {
    selectFile_ImportShapefile();
  });

  putAction("Import DXF", () -> {
    selectFile_ImportDxf();
  });

  putAction("Import PLY", () -> {
    selectFile_ImportPly();
  });

  putAction("Import LAS", () -> {
    selectFile_ImportLas();
  });

  putAction("Import DAE", () -> {
    selectFile_ImportDae();
  });

  putAction("Import SVG", () -> {
    selectFile_ImportSvg();
  });

  putAction("Import Commands", () -> {
    selectFile_RunScript();
  });

  putAction("Export 3D > OBJ (time-series)", () -> {
    exportObj_timeSeries();
  });

  putAction("Export 3D > OBJ (date-series)", () -> {
    exportObj_dateSeries();
  });

  putAction("Export 3D > OBJ", () -> {
    exportObj("");
  });

  putAction("Export 3D > DXF", () -> {
    exportDxf();
  });

  putAction("Export 3D > IFC", () -> {
    exportIfc();
  });

  putAction("Export 3D > STL", () -> {
    exportStl();
  });

  putAction("Export 3D > PLY", () -> {
    exportPly();
  });

  putAction("Export 3D > LAS", () -> {
    exportLas("");
  });

  putAction("Export 3D > HTML", () -> {
    exportHtml();
  });

  putAction("Export 3D > RAD", () -> {
    exportRadiance();
  });

  putAction("Export 3D > SCR", () -> {
    exportAutocadScript();
  });

  putAction("Export 3D > GeoJSON", () -> {
    exportGeojson();
  });

  // "Schedule" top menu tab (uiMenuBar.pde's own PARENT_SCHEDULE,
  // Alt+J) - every one of these reuses an existing function (either
  // already built standalone, or newly factored out into
  // scheduleMenuActions.pde specifically so the rollout Schedule tab's
  // own buttons and these menu items share one implementation apiece
  // rather than drifting out of sync with each other - see that file's
  // own header comment).
  putAction("Import P6 XML", () -> {
    selectFile_ImportP6xml();
  });

  putAction("Export P6 XML", () -> {
    exportP6xml();
  });

  // Schedule's own undo/redo history (undoRedoSchedule.pde) - separate
  // from Scene3D's/Viewport3D's/Station's/Viewport2D's own, same
  // independence those already have from each other. Never previously
  // reachable from any menu or keyboard shortcut, only ever called
  // internally by the Schedule-history machinery itself until now.
  putAction("Undo Schedule Change", () -> {
    undoScheduleChange();
  });

  putAction("Redo Schedule Change", () -> {
    redoScheduleChange();
  });

  putAction("New Root WBS", () -> {
    scheduleCreateRootWbs();
  });

  putAction("New Child WBS", () -> {
    scheduleCreateChildWbsUnderCurrent();
  });

  putAction("New Activity", () -> {
    scheduleCreateActivityUnderCurrentSelection();
  });

  putAction("Reschedule", () -> {
    scheduleReschedule();
  });

  putAction("Sync Shading to Activities", () -> {
    scheduleSyncShadingToActivities();
  });

  putAction("Sync Shading to As-Of Date", () -> {
    scheduleSyncShadingToAsOfDate();
  });

  putAction("Select All In Progress Faces", () -> {
    scheduleSelectAllInProgressFaces();
  });

  putAction("Select All In Progress Polylines", () -> {
    scheduleSelectAllInProgressPolylines();
  });

  putAction("Select All In Progress Solids", () -> {
    scheduleSelectAllInProgressSolids();
  });

  putAction("Select All In Progress Model1Ds", () -> {
    scheduleSelectAllInProgressModel1Ds();
  });

  putAction("Select All In Progress Model2Ds", () -> {
    scheduleSelectAllInProgressModel2Ds();
  });

  putAction("Select All In Progress Groups", () -> {
    scheduleSelectAllInProgressGroups();
  });

  putAction("Select All Completed Faces", () -> {
    scheduleSelectAllCompletedFaces();
  });

  putAction("Select All Completed Polylines", () -> {
    scheduleSelectAllCompletedPolylines();
  });

  putAction("Select All Completed Solids", () -> {
    scheduleSelectAllCompletedSolids();
  });

  putAction("Select All Completed Model1Ds", () -> {
    scheduleSelectAllCompletedModel1Ds();
  });

  putAction("Select All Completed Model2Ds", () -> {
    scheduleSelectAllCompletedModel2Ds();
  });

  putAction("Select All Completed Groups", () -> {
    scheduleSelectAllCompletedGroups();
  });

  putAction("Select All Not Started Faces", () -> {
    scheduleSelectAllNotStartedFaces();
  });

  putAction("Select All Not Started Polylines", () -> {
    scheduleSelectAllNotStartedPolylines();
  });

  putAction("Select All Not Started Solids", () -> {
    scheduleSelectAllNotStartedSolids();
  });

  putAction("Select All Not Started Model1Ds", () -> {
    scheduleSelectAllNotStartedModel1Ds();
  });

  putAction("Select All Not Started Model2Ds", () -> {
    scheduleSelectAllNotStartedModel2Ds();
  });

  putAction("Select All Not Started Groups", () -> {
    scheduleSelectAllNotStartedGroups();
  });

  putAction("Select All On Hold Faces", () -> {
    scheduleSelectAllOnHoldFaces();
  });

  putAction("Select All On Hold Polylines", () -> {
    scheduleSelectAllOnHoldPolylines();
  });

  putAction("Select All On Hold Solids", () -> {
    scheduleSelectAllOnHoldSolids();
  });

  putAction("Select All On Hold Model1Ds", () -> {
    scheduleSelectAllOnHoldModel1Ds();
  });

  putAction("Select All On Hold Model2Ds", () -> {
    scheduleSelectAllOnHoldModel2Ds();
  });

  putAction("Select All On Hold Groups", () -> {
    scheduleSelectAllOnHoldGroups();
  });

  putAction("Select All Delayed Faces", () -> {
    scheduleSelectAllDelayedFaces();
  });

  putAction("Select All Delayed Polylines", () -> {
    scheduleSelectAllDelayedPolylines();
  });

  putAction("Select All Delayed Solids", () -> {
    scheduleSelectAllDelayedSolids();
  });

  putAction("Select All Delayed Model1Ds", () -> {
    scheduleSelectAllDelayedModel1Ds();
  });

  putAction("Select All Delayed Model2Ds", () -> {
    scheduleSelectAllDelayedModel2Ds();
  });

  putAction("Select All Delayed Groups", () -> {
    scheduleSelectAllDelayedGroups();
  });

  putAction("Select All Critical Faces", () -> {
    scheduleSelectAllCriticalFaces();
  });

  putAction("Select All Critical Polylines", () -> {
    scheduleSelectAllCriticalPolylines();
  });

  putAction("Select All Critical Solids", () -> {
    scheduleSelectAllCriticalSolids();
  });

  putAction("Select All Critical Model1Ds", () -> {
    scheduleSelectAllCriticalModel1Ds();
  });

  putAction("Select All Critical Model2Ds", () -> {
    scheduleSelectAllCriticalModel2Ds();
  });

  putAction("Select All Critical Groups", () -> {
    scheduleSelectAllCriticalGroups();
  });

  putAction("Filter Non-Critical From Selection", () -> {
    scheduleFilterNonCriticalFromSelection();
  });

  putAction("Select Immediate Successors", () -> {
    scheduleSelectImmediateSuccessors();
  });

  putAction("Select All Successors", () -> {
    scheduleSelectAllSuccessors();
  });

  putAction("Select Immediate Predecessors", () -> {
    scheduleSelectImmediatePredecessors();
  });

  putAction("Select All Predecessors", () -> {
    scheduleSelectAllPredecessors();
  });

  putAction("Put Activity On Hold", () -> {
    schedulePutActivityOnHold();
  });

  putAction("Resume Activity", () -> {
    scheduleResumeActivity();
  });

  putAction("Set Baseline 1", () -> {
    scheduleSetBaseline1();
  });

  putAction("Set Baseline 2", () -> {
    scheduleSetBaseline2();
  });

  putAction("Delete Activity", () -> {
    scheduleDeleteCurrentActivity();
  });

  putAction("Delete WBS", () -> {
    scheduleDeleteCurrentWbs();
  });

  putAction("Purge Deleted Activities", () -> {
    schedulePurgeDeletedActivities();
  });

  putAction("New Calendar", () -> {
    scheduleCreateCalendar();
  });

  putAction("Compute Critical Path", () -> {
    scheduleComputeCriticalPath();
  });

  putAction("Select Likely Spatio-Temporal Clashes", () -> {
    scheduleSelectLikelySpatioTemporalClashes();
  });

  putAction("New Resource", () -> {
    scheduleCreateResource();
  });

  putAction("Check Resource Overallocation", () -> {
    scheduleCheckResourceOverallocation();
  });

  // Command-line-only Schedule actions (no menu entry - a menu click
  // supplies no text/number/target) - scheduleMenuActions.pde's own
  // "SECOND SECTION" header comment explains why each is registered
  // under a single, space-free token (e.g. "SetActivityName") rather
  // than a Title Case caption: that's what lets runScriptDispatch.pde's
  // matchFirstToken tier pass every later word through as this action's
  // own args[1..], instead of the other two match tiers' "at most one
  // trailing word" rule truncating a multi-word name. Each wrapper here
  // only parses/validates args shape - the actual guard (an
  // Activity/WBS actually selected) and write live in the shared
  // function it calls, same split putValueAction() (above) already uses
  // between arg-parsing and the field write itself.

  putAction("SetActivityName", (args) -> {
    if (args.length < 2) { printError("SetActivityName <text>"); return; }
    scheduleSetActivityName(scheduleJoinArgsFrom(args, 1));
  });

  putAction("SetActivityStatus", (args) -> {
    if (args.length < 2) { printError("SetActivityStatus <text>"); return; }
    scheduleSetActivityStatus(scheduleJoinArgsFrom(args, 1));
  });

  putAction("SetActivityCompletion", (args) -> {
    if (args.length < 2) { printError("SetActivityCompletion <0..1>"); return; }
    float v;
    try { v = Float.parseFloat(args[1]); }
    catch (Exception ex) { printError("Invalid value for SetActivityCompletion: " + args[1]); return; }
    scheduleSetActivityCompletion(v);
  });

  // "Parallelize Activity" (scheduleParallelizeActivityForkJoin(), scheduleParallelizeActivity.pde's
  // own header comment has the full design) - n <startPercent> <finishPercent> <wrap>,
  // wrap being "true"/"false" (anything else defaults false, same
  // tolerant boolean-parsing style scheduleDraftScheduleSequential's
  // own Spinner(boolean) uses elsewhere in this app).
  putAction("ParallelizeActivity", (args) -> {
    String usage = "ParallelizeActivity <n 2..16> <startPercent> <finishPercent> [wrapInWbs true|false]";
    if (args.length < 4) { printError(usage); return; }
    int n;
    float startPercent, finishPercent;
    try { n = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid number of parallel pieces for ParallelizeActivity: " + args[1]); return; }
    try { startPercent = Float.parseFloat(args[2]); }
    catch (Exception ex) { printError("Invalid Start % for ParallelizeActivity: " + args[2]); return; }
    try { finishPercent = Float.parseFloat(args[3]); }
    catch (Exception ex) { printError("Invalid Finish % for ParallelizeActivity: " + args[3]); return; }
    boolean wrapInWbs = args.length >= 5 && args[4].equalsIgnoreCase("true");
    scheduleParallelizeActivityForkJoin(n, startPercent, finishPercent, wrapInWbs);
  });

  // "Split Activity" (scheduleSplitActivity(), scheduleSplitActivity.pde's
  // own header comment has the full two-branch design) - <n> and <gap>
  // are IGNORED when the selected Activity is currently On Hold (that
  // branch derives its own cut point from suspendDate, no manual input
  // needed), but still required here since this one command line
  // covers both branches.
  putAction("SplitActivity", (args) -> {
    String usage = "SplitActivity <n 2..16> <gap> [wrapInWbs true|false]";
    if (args.length < 3) { printError(usage); return; }
    int n;
    float gap;
    try { n = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid number of pieces for SplitActivity: " + args[1]); return; }
    try { gap = Float.parseFloat(args[2]); }
    catch (Exception ex) { printError("Invalid gap for SplitActivity: " + args[2]); return; }
    boolean wrapInWbs = args.length >= 4 && args[3].equalsIgnoreCase("true");
    scheduleSplitActivity(n, gap, wrapInWbs);
  });

  putAction("SetActivityPlannedStart", (args) -> {
    if (args.length < 2) { printError("SetActivityPlannedStart <yyyy-MM-dd|clear>"); return; }
    scheduleSetActivityPlannedStart(args[1]);
  });

  putAction("SetActivityPlannedFinish", (args) -> {
    if (args.length < 2) { printError("SetActivityPlannedFinish <yyyy-MM-dd|clear>"); return; }
    scheduleSetActivityPlannedFinish(args[1]);
  });

  putAction("SetActivityActualStart", (args) -> {
    if (args.length < 2) { printError("SetActivityActualStart <yyyy-MM-dd|clear>"); return; }
    scheduleSetActivityActualStart(args[1]);
  });

  putAction("SetActivityActualFinish", (args) -> {
    if (args.length < 2) { printError("SetActivityActualFinish <yyyy-MM-dd|clear>"); return; }
    scheduleSetActivityActualFinish(args[1]);
  });

  // Project-wide, like Set Baseline 1/Set Baseline 2 - not tied to any
  // currently selected Activity, unlike the four date setters just
  // above.
  putAction("SetAsOfDate", (args) -> {
    if (args.length < 2) { printError("SetAsOfDate <yyyy-MM-dd|clear>"); return; }
    scheduleSetAsOfDate(args[1]);
  });

  putAction("SetWbsCode", (args) -> {
    if (args.length < 2) { printError("SetWbsCode <text>"); return; }
    scheduleSetWbsCode(scheduleJoinArgsFrom(args, 1));
  });

  putAction("SetWbsName", (args) -> {
    if (args.length < 2) { printError("SetWbsName <text>"); return; }
    scheduleSetWbsName(scheduleJoinArgsFrom(args, 1));
  });

  putAction("ReparentWbs", (args) -> {
    if (args.length < 2) { printError("ReparentWbs <root|wbsIndex>"); return; }
    int target;
    if (args[1].equalsIgnoreCase("root")) {
      target = -1;
    } else {
      try { target = Integer.parseInt(args[1]); }
      catch (Exception ex) { printError("Invalid target for ReparentWbs: " + args[1]); return; }
    }
    scheduleReparentCurrentWbs(target);
  });

  putAction("AddLink", (args) -> {
    if (args.length < 5) { printError("AddLink <targetActivityIndex> <to|from> <FS|SS|FF|SF> <lagDays>"); return; }
    int target;
    try { target = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid target Activity index for AddLink: " + args[1]); return; }
    boolean isFromCurrent;
    if (args[2].equalsIgnoreCase("to")) isFromCurrent = true;
    else if (args[2].equalsIgnoreCase("from")) isFromCurrent = false;
    else { printError("AddLink direction must be \"to\" or \"from\", not: " + args[2]); return; }
    float lag;
    try { lag = Float.parseFloat(args[4]); }
    catch (Exception ex) { printError("Invalid lag for AddLink: " + args[4]); return; }
    scheduleAddLinkFromCurrentActivity(target, isFromCurrent, args[3], lag);
  });

  putAction("RemoveLink", (args) -> {
    if (args.length < 2) { printError("RemoveLink <linkIndex>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid link index for RemoveLink: " + args[1]); return; }
    scheduleRemoveLinkAt(idx);
  });

  putAction("Link Current Selection", () -> {
    scheduleLinkCurrentSelectionToCurrentActivity();
  });

  putAction("Auto Link And Activity From Selected Faces", () -> {
    scheduleAutoLinkAndActivityFromSelectedFaces();
  });

  putAction("Draft Schedule From Selected Faces", () -> {
    scheduleDraftScheduleFromSelectedFaces();
  });

  putAction("SetProductionRate", (args) -> {
    if (args.length < 2) { printError("SetProductionRate <m2PerDay>"); return; }
    float rate;
    try { rate = Float.parseFloat(args[1]); }
    catch (Exception ex) { printError("Invalid rate for SetProductionRate: " + args[1]); return; }
    scheduleSetProductionRate(rate);
  });

  putAction("SetDraftScheduleSequential", (args) -> {
    if (args.length < 2) { printError("SetDraftScheduleSequential <true|false>"); return; }
    scheduleSetDraftScheduleSequential(Boolean.parseBoolean(args[1]));
  });

  putAction("Auto Link And Activity From Selected Polylines", () -> {
    scheduleAutoLinkAndActivityFromSelectedPolylines();
  });

  putAction("Draft Schedule From Selected Polylines", () -> {
    scheduleDraftScheduleFromSelectedPolylines();
  });

  putAction("SetPolylineProductionRate", (args) -> {
    if (args.length < 2) { printError("SetPolylineProductionRate <mPerDay>"); return; }
    float rate;
    try { rate = Float.parseFloat(args[1]); }
    catch (Exception ex) { printError("Invalid rate for SetPolylineProductionRate: " + args[1]); return; }
    scheduleSetProductionRateForPolylines(rate);
  });

  putAction("Attempt Write Reduce Duration Candidates From Selected WBS", () -> {
    scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();
  });

  putAction("Attempt Write Reduce Overallocation Candidates From Selected WBS", () -> {
    scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();
  });

  // Bare menu caption, no arguments - same shape as every other dialog-
  // opening caption in this file (New/Open/Save As/Import */Import
  // Commands). A path argument is NOT taken here: this app's own
  // established convention (see e.g. SAVE.AS/IMPORT.OBJ, documented
  // under command/README.md's "Core commands") is that a caption with
  // spaces stays bare/dialog-only, and the dotted single-token spelling
  // is the one that accepts a trailing path - see
  // ATTEMPT.REVISE.SCHEDULE.FROM.CANDIDATE's own switch-case entry
  // (runScript.pde) for that form, which is what actually makes this
  // command runnable under USER=AUTO. Confirmed empirically (not just
  // by reading the dialog code) that this bare form really is a no-op,
  // not a hang, when there's no window manager to host the dialog: it
  // just silently does nothing, which is also why a script meaning to
  // apply a candidate must use the dotted form, never this one.
  putAction("Attempt Revise Schedule From Candidate", () -> {
    selectFile_AttemptReviseScheduleFromCandidate();
  });

  putAction("UnlinkObject", (args) -> {
    if (args.length < 3) { printError("UnlinkObject <category> <index>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[2]); }
    catch (Exception ex) { printError("Invalid index for UnlinkObject: " + args[2]); return; }
    scheduleUnlinkObject(args[1], idx);
  });

  // Command-line-only - switches the rollout side panel to one of the
  // Schedule tab's own children (scheduleShowTab(), scheduleMenuActions.pde),
  // the same way clicking that child's own header button would. No menu
  // entry: a real click is already the easiest way to do this during
  // normal use, same reason the per-entity schedule setters above have
  // none either - these exist for an image-regression test (command/test/
  // *.svs) to get a specific Schedule child tab actually on screen before
  // its own REC.png fires, without driving the mouse (RecordFrame()
  // captures the whole window, rollout panel included, so a screenshot of
  // a particular tab is only meaningful if that tab is the one actually
  // selected at the moment it fires). The "^Schedule" action just above
  // (built from UI_menuBar.Items, near the top of this function) only
  // opens the TOP MENU BAR's own dropdown overlay - a separate piece of
  // UI state from which child tab the SIDE ROLLOUT PANEL is showing.
  putAction("Show Schedule Activities", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_ACTIVITIES);
  });

  putAction("Show Schedule Selected Activity", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_SELECTED_ACTIVITY);
  });

  putAction("Show Schedule Link Selection", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_LINK_SELECTION);
  });

  putAction("Show Schedule Calendars", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_CALENDARS);
  });

  putAction("Show Schedule Critical Path", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_CRITICAL_PATH);
  });

  putAction("Show Schedule Clash Detection", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_CLASH_DETECTION);
  });

  putAction("Show Schedule Resources", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_RESOURCES);
  });

  putAction("Show Schedule Gantt", () -> {
    scheduleShowTab(UI_rollout.CHILD_SCHEDULE_GANTT);
  });

  // Command-line-only Calendar actions (calendars.pde) - no menu entry
  // beyond the plain "New Calendar" above, same reason every other
  // command here has none: each of these needs a Calendar index (and,
  // for most, further text/number/date args) a menu click can't supply.

  putAction("SetDefaultCalendar", (args) -> {
    if (args.length < 2) { printError("SetDefaultCalendar <calendarIndex|none>"); return; }
    int idx;
    if (args[1].equalsIgnoreCase("none")) {
      idx = -1;
    } else {
      try { idx = Integer.parseInt(args[1]); }
      catch (Exception ex) { printError("Invalid Calendar index for SetDefaultCalendar: " + args[1]); return; }
    }
    scheduleSetDefaultCalendar(idx);
  });

  putAction("SetCalendarName", (args) -> {
    if (args.length < 3) { printError("SetCalendarName <calendarIndex> <text>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for SetCalendarName: " + args[1]); return; }
    scheduleSetCalendarName(idx, scheduleJoinArgsFrom(args, 2));
  });

  putAction("ToggleCalendarWorkingDay", (args) -> {
    if (args.length < 3) { printError("ToggleCalendarWorkingDay <calendarIndex> <0=Sun..6=Sat>"); return; }
    int idx, dow;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for ToggleCalendarWorkingDay: " + args[1]); return; }
    try { dow = Integer.parseInt(args[2]); }
    catch (Exception ex) { printError("Invalid day of week for ToggleCalendarWorkingDay: " + args[2]); return; }
    scheduleToggleCalendarWorkingDay(idx, dow);
  });

  putAction("AddCalendarExceptionDay", (args) -> {
    if (args.length < 3) { printError("AddCalendarExceptionDay <calendarIndex> <yyyy-MM-dd>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for AddCalendarExceptionDay: " + args[1]); return; }
    scheduleAddCalendarExceptionDay(idx, args[2]);
  });

  putAction("RemoveCalendarExceptionDay", (args) -> {
    if (args.length < 3) { printError("RemoveCalendarExceptionDay <calendarIndex> <yyyy-MM-dd>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for RemoveCalendarExceptionDay: " + args[1]); return; }
    scheduleRemoveCalendarExceptionDay(idx, args[2]);
  });

  putAction("GenerateSpringTideExceptionDays", (args) -> {
    String usage = "GenerateSpringTideExceptionDays <calendarIndex> <startDate:yyyy-MM-dd> <endDate:yyyy-MM-dd> <daysBefore> <daysAfter>";
    if (args.length < 6) { printError(usage); return; }
    int idx, daysBefore, daysAfter;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for GenerateSpringTideExceptionDays: " + args[1]); return; }
    try { daysBefore = Integer.parseInt(args[4]); }
    catch (Exception ex) { printError("GenerateSpringTideExceptionDays: invalid daysBefore \"" + args[4] + "\"."); return; }
    try { daysAfter = Integer.parseInt(args[5]); }
    catch (Exception ex) { printError("GenerateSpringTideExceptionDays: invalid daysAfter \"" + args[5] + "\"."); return; }
    scheduleGenerateSpringTideExceptionDays(idx, args[2], args[3], daysBefore, daysAfter);
  });

  // Calendar Seasons - climate/forecast-aware recurring blackouts on
  // top of the plain weekday mask/exceptionDays above. Single
  // camelCase tokens, not the multi-word captions discussed while
  // designing this feature, because of runScriptDispatch.pde's own
  // dispatch-tier limits (this section's own header comment above
  // AddLink's precedent, scheduleMenuActions.pde, has the full
  // reasoning). See calendars.pde's own CalendarSeason class for what
  // each command is actually building.

  putAction("AddCalendarSeason", (args) -> {
    if (args.length < 5) { printError("AddCalendarSeason <calendarIndex> <startMM-dd> <endMM-dd> <name>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for AddCalendarSeason: " + args[1]); return; }
    int[] startMD = scheduleParseMonthDayArg(args[2]);
    if (startMD == null) { printError("AddCalendarSeason: invalid start date \"" + args[2] + "\" - use MM-dd."); return; }
    int[] endMD = scheduleParseMonthDayArg(args[3]);
    if (endMD == null) { printError("AddCalendarSeason: invalid end date \"" + args[3] + "\" - use MM-dd."); return; }
    scheduleAddCalendarSeason(idx, startMD[0], startMD[1], endMD[0], endMD[1], scheduleJoinArgsFrom(args, 4));
  });

  putAction("GenerateClimateSeason", (args) -> {
    String usage = "GenerateClimateSeason <calendarIndex> <layer> <stat> <below|above> <threshold> <name>";
    if (args.length < 2) { printError(usage); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for GenerateClimateSeason: " + args[1]); return; }

    String[] layerPhrases = new String[allLayers.length];
    for (int i = 0; i < allLayers.length; i++) layerPhrases[i] = allLayers[i].descriptions[Language_EN];

    int[] consumed = new int[1];
    int layerPos = scheduleMatchPhraseAt(args, 2, layerPhrases, consumed);
    if (layerPos < 0) {
      printError("GenerateClimateSeason: unrecognized layer name - use the exact layer name, e.g. \"Surface Air Temperature\".");
      return;
    }
    int layerId = allLayers[layerPos].id;
    int next = 2 + consumed[0];

    int statPos = scheduleMatchPhraseAt(args, next, STAT_N_Title, consumed);
    if (statPos < 0) {
      printError("GenerateClimateSeason: unrecognized stat name - use one of: " + join(STAT_N_Title, ", ") + ".");
      return;
    }
    int statId = statPos;
    next = next + consumed[0];

    if (next >= args.length) { printError(usage); return; }
    String comparisonWord = args[next];
    boolean comparisonBelow;
    if (comparisonWord.equalsIgnoreCase("below")) comparisonBelow = true;
    else if (comparisonWord.equalsIgnoreCase("above")) comparisonBelow = false;
    else { printError("GenerateClimateSeason: comparison must be \"below\" or \"above\", not \"" + comparisonWord + "\"."); return; }
    next++;

    if (next >= args.length) { printError(usage); return; }
    float threshold;
    try { threshold = Float.parseFloat(args[next]); }
    catch (Exception ex) { printError("GenerateClimateSeason: invalid threshold \"" + args[next] + "\"."); return; }
    next++;

    String name = (next < args.length) ? scheduleJoinArgsFrom(args, next) : "";
    scheduleGenerateClimateSeason(idx, layerId, statId, comparisonBelow, threshold, name);
  });

  putAction("RefineCalendarSeasonWithEnsembleForecast", (args) -> {
    if (args.length < 3) { printError("RefineCalendarSeasonWithEnsembleForecast <calendarIndex> <seasonIndex> [TwoWay|OneWay]"); return; }
    int idx, seasonIdx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for RefineCalendarSeasonWithEnsembleForecast: " + args[1]); return; }
    try { seasonIdx = Integer.parseInt(args[2]); }
    catch (Exception ex) { printError("Invalid season index for RefineCalendarSeasonWithEnsembleForecast: " + args[2]); return; }
    boolean twoWay = true;
    if (args.length >= 4) {
      if (args[3].equalsIgnoreCase("OneWay")) twoWay = false;
      else if (args[3].equalsIgnoreCase("TwoWay")) twoWay = true;
      else { printError("RefineCalendarSeasonWithEnsembleForecast: mode must be \"TwoWay\" or \"OneWay\", not \"" + args[3] + "\"."); return; }
    }
    scheduleRefineCalendarSeasonWithEnsembleForecast(idx, seasonIdx, twoWay);
  });

  putAction("RemoveCalendarSeason", (args) -> {
    if (args.length < 3) { printError("RemoveCalendarSeason <calendarIndex> <seasonIndex>"); return; }
    int idx, seasonIdx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Calendar index for RemoveCalendarSeason: " + args[1]); return; }
    try { seasonIdx = Integer.parseInt(args[2]); }
    catch (Exception ex) { printError("Invalid season index for RemoveCalendarSeason: " + args[2]); return; }
    scheduleRemoveCalendarSeason(idx, seasonIdx);
  });

  putAction("SetActivityCalendar", (args) -> {
    if (args.length < 2) { printError("SetActivityCalendar <calendarIndex|default>"); return; }
    int idx;
    if (args[1].equalsIgnoreCase("default")) {
      idx = -1;
    } else {
      try { idx = Integer.parseInt(args[1]); }
      catch (Exception ex) { printError("Invalid Calendar index for SetActivityCalendar: " + args[1]); return; }
    }
    scheduleSetActivityCalendar(idx);
  });

  // Command-line-only Resource/ResourceAssignment actions (resources.pde) -
  // no menu entry beyond the plain "New Resource"/"Check Resource
  // Overallocation" above, same reason every other command here has
  // none: each of these needs a Resource/assignment index (and, for
  // most, further text/number args) a menu click can't supply.

  putAction("SetResourceName", (args) -> {
    if (args.length < 3) { printError("SetResourceName <resourceIndex> <text>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Resource index for SetResourceName: " + args[1]); return; }
    scheduleSetResourceName(idx, scheduleJoinArgsFrom(args, 2));
  });

  putAction("SetResourceMaxAvailability", (args) -> {
    if (args.length < 3) { printError("SetResourceMaxAvailability <resourceIndex> <units>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Resource index for SetResourceMaxAvailability: " + args[1]); return; }
    float v;
    try { v = Float.parseFloat(args[2]); }
    catch (Exception ex) { printError("Invalid units for SetResourceMaxAvailability: " + args[2]); return; }
    scheduleSetResourceMaxAvailability(idx, v);
  });

  putAction("AssignResource", (args) -> {
    if (args.length < 3) { printError("AssignResource <resourceIndex> <units>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid Resource index for AssignResource: " + args[1]); return; }
    float units;
    try { units = Float.parseFloat(args[2]); }
    catch (Exception ex) { printError("Invalid units for AssignResource: " + args[2]); return; }
    scheduleAssignResourceToCurrentActivity(idx, units);
  });

  putAction("RemoveResourceAssignment", (args) -> {
    if (args.length < 2) { printError("RemoveResourceAssignment <assignmentIndex>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid assignment index for RemoveResourceAssignment: " + args[1]); return; }
    scheduleRemoveResourceAssignment(idx);
  });

  putAction("SetResourceAssignmentUnits", (args) -> {
    if (args.length < 3) { printError("SetResourceAssignmentUnits <assignmentIndex> <units>"); return; }
    int idx;
    try { idx = Integer.parseInt(args[1]); }
    catch (Exception ex) { printError("Invalid assignment index for SetResourceAssignmentUnits: " + args[1]); return; }
    float units;
    try { units = Float.parseFloat(args[2]); }
    catch (Exception ex) { printError("Invalid units for SetResourceAssignmentUnits: " + args[2]); return; }
    scheduleSetResourceAssignmentUnits(idx, units);
  });

  putAction("Export 3D > KML", () -> {
    exportKml();
  });

  putAction("Export 3D > CityGML", () -> {
    exportCitygml();
  });

  putAction("Export 3D > Shapefile", () -> {
    exportShapefile();
  });

  putAction("Export 3D > TopoJSON", () -> {
    exportTopojson();
  });

  // One combined command rather than thirty separate ones - all 7 modes
  // (sonification.pde's own SONIFICATION_MODE_ABSOLUTE/_NORMALIZED/
  // _OVERLAID/_OVERLAPPED/_CHORD/_CHORD3/_CHORD5), with Absolute/
  // Normalized/Overlaid each sounded twice more - once per melody shape
  // (SONIFICATION_MELODY_SHAPE_MIRROR/_ASCENT, sonificationModeUsesMelodyShape()
  // below is exactly this 3-mode list) - for 10 captures total, in three
  // outputs each (exportSonificationMidi.pde's own Standard MIDI Files for
  // playback, exportSonificationMusicXML.pde's own MusicXML scores for
  // real engraved sheet music, and - new - a PNG of that mode's own
  // piano-roll/hourly-chart panel, embedded as the MusicXML's own
  // title-page <credit-image> so the printed score carries a picture
  // of the very data it's made from) are cheap to produce and someone
  // comparing them would otherwise have to run this ten times by hand
  // (switching view/mode/shape each time) anyway, so a single action
  // produces every file in one go.
  //
  // Unlike the .mid/.musicxml writes, the PNG can't be captured
  // synchronously in this same Java callback: "Save PNG Time Graph"
  // (STUDY.record_PNG, below) only sets a flag that STUDY's own next
  // real draw() actually renders and saves (lastSavedStudyPNG's own
  // doc comment, saveImage.pde, has the full reasoning) - there's no
  // way to request a capture and read back its result within one
  // synchronous call the way every other piece of this feature works.
  // So this action queues a script-like sequence instead
  // (queuePendingScriptLines()/pendingScriptLines, runScript.pde - the
  // exact mechanism every "=======" divider already uses in this
  // app's own .svs test scripts to force a real frame boundary)
  // rather than looping in Java: one view-layout switch, then, per
  // mode, a "request this mode's capture" step and (one frame later) a
  // "read back the capture and write this mode's files" step, each
  // pair separated by its own divider so the capture genuinely has a
  // frame to render+save in before anything tries to read it.
  //
  // plotLayoutIndex/sonificationMode are set directly here (not via
  // "Sonification Piano-Roll and Hourly Climate/Weather Plots", whose
  // own comment above explains it delegates to "Next Sonification
  // Visualization Mode" instead of switching layout when already on
  // Layout 9 - exactly the ambiguity a fixed starting mode needs to
  // avoid) - a plain field write, same as every other "Layout N"
  // action's own body.
  //
  // "Export Sonification Finish Mode Step" (below) is the read-the-
  // result half of each per-mode pair - parameterless, always acting
  // on whatever STUDY.sonificationMode currently is, which by the time
  // it runs (one frame after its own "Save PNG Time Graph") is
  // guaranteed to be exactly the mode that frame just rendered and
  // captured.
  putAction("Export Sonification > Well-Tempered Variations", () -> {
    STUDY.plotLayoutIndex = 9;
    STUDY.sonificationMode = SONIFICATION_MODE_ABSOLUTE;
    STUDY.revise();

    ArrayList<String> lines = new ArrayList<String>();

    // "Display All Viewports" (viewLayout, updateFrameLayout.pde) is
    // only needed - and only queued, with its own divider - when some
    // OTHER layout is currently active; UI_setTo_Viewport() (uiSetTo.pde)
    // doesn't itself check whether it's already at the layout it's
    // being told to switch to, so calling it unconditionally here would
    // re-trigger a pane resize/revise - and the frame-delay divider that
    // has to follow one (see the comment on "Export Sonification Finish
    // Mode Step" below) - even on the common case where the person is
    // already on Display All Viewports (viewLayout's own default, 0)
    // when they run this. Skipping it there also means the very first
    // "Save PNG Time Graph" below can run with no divider ahead of it -
    // STUDY.plotLayoutIndex (just set above) is STUDY's own internal
    // sub-plot choice, not a window-pane size, so it needs no resize
    // frame of its own to take effect, unlike viewLayout.
    if (viewLayout != 0) {
      lines.add("Display All Viewports");
      lines.add("=======");
    }

    // Absolute/Normalized/Overlaid each now get a SECOND capture+export
    // pass, at SONIFICATION_MELODY_SHAPE_ASCENT, right after their
    // Mirror-shaped one - sonificationModeUsesMelodyShape() (sonification.pde)
    // is exactly the 3-mode list this decides against, so a future mode
    // this feature adds only grows this sequence automatically if it
    // also returns true there, with no separate list to remember to
    // update here too. "Reset Sonification Melody Shape" (above) runs
    // right after every mode switch, before that mode's own first
    // (always Mirror-shaped) capture - cheaper and far less fragile than
    // tracking which shape the previous mode's own last pass left
    // selected and emitting a conditional toggle to match, especially
    // since a person's own earlier manual browsing (also via "Next
    // Sonification Melody Shape") could have left it on Ascent before
    // this action ever ran at all.
    for (int mode = 0; mode < SONIFICATION_MODE_COUNT; mode++) {
      if (mode > 0) lines.add("Next Sonification Visualization Mode");
      lines.add("Reset Sonification Melody Shape");
      lines.add("Save PNG Time Graph");
      lines.add("=======");
      lines.add("Export Sonification Finish Mode Step");
      lines.add("=======");

      if (sonificationModeUsesMelodyShape(mode)) {
        lines.add("Next Sonification Melody Shape"); // Mirror -> Ascent, unambiguous right after the Reset above
        lines.add("Save PNG Time Graph");
        lines.add("=======");
        lines.add("Export Sonification Finish Mode Step");
        lines.add("=======");
      }
    }
    // The loop above always appends a trailing divider after its very
    // last "Export Sonification Finish Mode Step" (needed as a
    // SEPARATOR between every pair but this one), so it's trimmed off
    // here instead of each iteration re-deriving "is this the actual
    // last line this whole sequence will ever add" (which, once Ascent
    // passes aren't evenly one-per-mode anymore, is no longer as simple
    // as the old "mode < SONIFICATION_MODE_COUNT - 1" check this
    // replaced).
    if (!lines.isEmpty() && lines.get(lines.size() - 1).equals("=======")) lines.remove(lines.size() - 1);

    queuePendingScriptLines(lines.toArray(new String[0]));
  });

  // The read-the-result half of "Export Sonification > Well-Tempered
  // Variations" above - see its own comment for why this has to be a
  // separate, later-queued step rather than something that action can
  // do synchronously. No menu row of its own, same as "Next/Previous
  // Sonification Visualization Mode" - purely an internal step of that
  // one command's own queued sequence, not something a person would
  // run on its own (running it without that sequence's own preceding
  // "Save PNG Time Graph" and frame divider would just reuse whatever
  // lastSavedStudyPNG already held from an earlier, unrelated capture,
  // or null if none has run yet this session).
  putAction("Export Sonification Finish Mode Step", () -> {
    int mode = STUDY.sonificationMode;
    int melodyShape = STUDY.sonificationMelodyShape;
    String headerImageFilename = sonificationHeaderPngFilename(mode, melodyShape);
    exportSonificationMidi(mode, melodyShape);
    exportSonificationMusicXML(mode, melodyShape, headerImageFilename);

    // On the LAST mode only (Chord5, SONIFICATION_MODE_COUNT-1 - the
    // cycle runs Absolute/Normalized/Overlaid/Overlapped then
    // Chord/Chord3/Chord5, so Chord5 is the one this comment's own
    // "last mode" means): every "Save PNG Time Graph" in this
    // sequence briefly bumps
    // STUDY.ImageScale to 2 for its own capture frame
    // (updateImageScale(), viewport2D.pde), which already calls
    // reviseAll() itself - "only when we need to redraw these due to
    // gl context lost" (reviseAll()'s own comment, globalFunctions.pde)
    // - the moment ImageScale changes. But ImageScale only ever drops
    // back to 1 (triggering that same reviseAll()) on a LATER frame
    // where updateImageScale() runs again with record_PNG already
    // false - and for every mode but this last one, this sequence's
    // own very next step re-sets record_PNG=true for the NEXT mode's
    // capture before that ever happens, so ImageScale simply stays at
    // 2 the whole time (2->2, no transition, no reviseAll() call).
    // After this last mode, nothing in this sequence calls
    // STUDY.revise() again, so that final 2->1 transition - and the gl-
    // context-restoring reviseAll() that comes with it - would never
    // actually run on its own. Calling it directly here, once, is the
    // explicit equivalent of that missing final transition.
    if (mode == SONIFICATION_MODE_COUNT - 1) reviseAll();
  });

  // No-arg default (today's UTC date, hourly, station position) - see
  // exportEphemerisUtc.pde's own header comment. EXPORT.EPHEMERIS.UTC
  // (runScript.pde/extraCommands.pde) is the full, argument-taking
  // version of the same command, dispatched through the switch-case
  // the way every other dotted-caps EXPORT.* command is, not through
  // allActions - no bypassAllActionsFor entry is needed here since
  // this bare caption's own key ("export 3d > ephemeris") can never
  // match EXPORT.EPHEMERIS.UTC's single first token either way.
  // (Originally "Export 3D > SUNMOON"/EXPORT.SUNMOON.UTC, renamed once
  // planets were accepted onto this feature's own roadmap.)
  putAction("Export 3D > EPHEMERIS", () -> {
    exportEphemerisUtc();
  });

  putAction("Quit", () -> {
    println();
    exit();
  });

  putAction("Wind Pattern (Active)", () -> setimpactGraphIndex(impactGraphIndex_WIND_ACTIVE, true));

  putAction("Wind Pattern (Passive)", () -> setimpactGraphIndex(impactGraphIndex_WIND_PASSIVE, true));

  putAction("Skin Potential (Active)", () -> setimpactGraphIndex(impactGraphIndex_URBAN_ACTIVE, false));

  putAction("Skin Potential (Passive)", () -> setimpactGraphIndex(impactGraphIndex_URBAN_PASSIVE, false));

  putAction("Pose Potential (Active)", () -> setimpactGraphIndex(impactGraphIndex_GLOBAL_ACTIVE, false));

  putAction("Pose Potential (Passive)", () -> setimpactGraphIndex(impactGraphIndex_GLOBAL_PASSIVE, false));

  putAction("Hourly Sun (Active)", () -> setimpactGraphIndex(impactGraphIndex_SUNPATH_ACTIVE, false));

  putAction("Hourly Sun (Passive)", () -> setimpactGraphIndex(impactGraphIndex_SUNPATH_PASSIVE, false));

  putAction("Sun Path (Active)", () -> setimpactGraphIndex(impactGraphIndex_CYCLES_ACTIVE, false));

  putAction("Sun Path (Passive)", () -> setimpactGraphIndex(impactGraphIndex_CYCLES_PASSIVE, false));

  putAction("Prebake Selected Sections", () -> {
    // render_ShadowsOnSections() now takes its sections as an
    // explicit argument (solarImpacts.pde's own comment on why) - this
    // caller means "whatever's currently selected", same as always, so
    // it just passes Select3D.sectionSelection straight through.
    allSolarImpacts.render_ShadowsOnSections(Select3D.sectionSelection);

    view_changed();
  });

  putAction("Process Active Impact on Selected Sections", () -> {
    STUDY.impactGraphIndex = impactGraphIndex_URBAN_ACTIVE;
    // Same reasoning as "Prebake Selected Sections" just above.
    allSolarImpacts.calculate_ImpactOnSections(Select3D.sectionSelection);

    view_changed();
  });

  putAction("Process Passive Impact on Selected Sections", () -> {
    STUDY.impactGraphIndex = impactGraphIndex_URBAN_PASSIVE;
    // Same reasoning as "Prebake Selected Sections" just above.
    allSolarImpacts.calculate_ImpactOnSections(Select3D.sectionSelection);

    view_changed();
  });

  putAction("Process Solid Impact on Selected Sections", () -> {
    allSolidImpacts.calculate_ImpactOnSections();

    view_changed();
  });

  putAction("Run 3D Wind Model", () -> {
    allSolidImpacts.calculate_WindFlow();

    view_changed();
  });

  putAction("Stop Recording", () -> {
    stopAllRecording();

    UI_rollout.revise();
  });

  putAction("Record Time Graph", () -> {
    stopAllRecording();
    STUDY.record_AUTO = true;

    UI_rollout.revise();
  });

  putAction("Record Map Graph", () -> {
    stopAllRecording();
    WORLD.record_AUTO = true;

    UI_rollout.revise();
  });

  putAction("Record Solid Graph", () -> {
    stopAllRecording();
    WIN3D.record_AUTO = true;

    UI_rollout.revise();
  });

  putAction("Record Screenshot", () -> {
    stopAllRecording();
    FRAME_record_AUTO = true;

    UI_rollout.revise();
  });

  putAction("Save PDF Time Graph", () -> {
    STUDY.record_PDF = true;
    STUDY.revise();
  });

  putAction("Save JPG Time Graph", () -> {
    STUDY.record_JPG = true;
    STUDY.revise();
  });

  putAction("Save PNG Time Graph", () -> {
    STUDY.record_PNG = true;
    STUDY.revise();
  });

  putAction("Save TIFF Time Graph", () -> {
    STUDY.record_TIFF = true;
    STUDY.revise();
  });

  putAction("Save BMP Time Graph", () -> {
    STUDY.record_BMP = true;
    STUDY.revise();
  });

  putAction("Save JPG Map Graph", () -> {
    WORLD.record_JPG = true;
    WORLD.revise();
  });

  putAction("Save PNG Map Graph", () -> {
    WORLD.record_PNG = true;
    WORLD.revise();
  });

  putAction("Save TIFF Map Graph", () -> {
    WORLD.record_TIFF = true;
    WORLD.revise();
  });

  putAction("Save BMP Map Graph", () -> {
    WORLD.record_BMP = true;
    WORLD.revise();
  });

  putAction("Save PDF Map Graph", () -> {
    WORLD.record_PDF = true;
    WORLD.revise();
  });

  putAction("Save JPG 3D Graph", () -> {
    WIN3D.record_JPG = true;

    view_changed();
  });

  putAction("Save PNG 3D Graph", () -> {
    WIN3D.record_PNG = true;

    view_changed();
  });

  putAction("Save TIFF 3D Graph", () -> {
    WIN3D.record_TIFF = true;

    view_changed();
  });

  putAction("Save BMP 3D Graph", () -> {
    WIN3D.record_BMP = true;

    view_changed();
  });

  putAction("Save JPG 3D Graph (Full-Period)", () -> {
    WIN3D.fullPeriod_IMG = true;
    WIN3D.record_JPG = true;

    view_changed();
  });

  putAction("Save PNG 3D Graph (Full-Period)", () -> {
    WIN3D.fullPeriod_IMG = true;
    WIN3D.record_PNG = true;

    view_changed();
  });

  putAction("Save TIFF 3D Graph (Full-Period)", () -> {
    WIN3D.fullPeriod_IMG = true;
    WIN3D.record_TIFF = true;

    view_changed();
  });

  putAction("Save BMP 3D Graph (Full-Period)", () -> {
    WIN3D.fullPeriod_IMG = true;
    WIN3D.record_BMP = true;

    view_changed();
  });

  putAction("Screenshot", () -> {
    FRAME_record_IMG = true;
  });

  putAction("Click Screenshot", () -> {
    FRAME_click_IMG = true;
  });

  putAction("Drag Screenshot", () -> {
    FRAME_drag_IMG = true;
  });

  putAction("Update Station", () -> {
    update_station(-1);
  });

  putAction("Load Terrain Mesh", () -> {
    Terrain.update_textures();
  });

  putAction("Load Terrain Texture", () -> {
    Terrain.update_textures();
  });

  putAction("Download Terrain Mesh", () -> {
    Terrain.download_mesh();
  });

  putAction("Download Terrain Texture", () -> {
    Terrain.download_textures();
  });

  putAction("Load Troposphere", () -> {
    Tropo3D.download_images();
    Tropo3D.displaySurface = true;
    WORLD.revise();
    WIN3D.revise();
  });

  putAction("Download Ensemble Observation", () -> {
    download_ensembleObservation(TIME.year, TIME.month, TIME.day, TIME.hour);;
  });

  putAction("Download NAEFS Forecast", () -> {
    download_NAEFS(TIME.year, TIME.month, TIME.day, TIME.hour);
  });

  putAction("Download Climate Archive", () -> {
    downloadClimateArchive();
  });

  putAction("Download Climate Typical Year", () -> {
    download_climateTypicalYear();
  });

  putAction("Update Climate Typical Year", () -> {
    currentDataSource = dataID_climateTypicalYear;

    climateTypicalYearShouldLoad = true;
    update_climateTypicalYear();
  });

  // Same gap, same scripted fix, as SetClimateEngineeringFilename
  // below, just for the TMY/CWEC station file (input/climate/TMYEPW/)
  // instead - e.g. "CAN_ON_Toronto.716240_CWEC" for the real bundled
  // Toronto station (no ".epw", update_climateTypicalYear() appends
  // that itself). Run before "Update Climate Typical Year"/"Use
  // Climate Typical Year" above, which is what actually reads the
  // file.
  putAction("SetClimateTypicalYearFilename", (args) -> {
    if (args.length < 2) { printError("SetClimateTypicalYearFilename <name>"); return; }
    STATION.setClimateTypicalYearFilename(args[1]);
  });

  putAction("Update Climate Engineering", () -> {
    currentDataSource = dataID_climateEngineering;

    climateEngineeringShouldLoad = true;
    update_climateEngineering();
  });

  // STATION.climateEngineeringFilename (station.pde) is otherwise only
  // ever set by clicking a station marker on the map
  // (selectClimateEngineeringStation(), mouseClicked.pde) - there's no
  // mouse to click from a script, so this is the scripted equivalent:
  // picks a specific real CWEEDS station file by its own exact
  // filename (no ".WY3", update_climateEngineering() appends that
  // itself), e.g. "CAN_ON_TORONTO-INTL-A_6158731_CWEEDS2011_1998-2017"
  // for the real bundled Toronto station (input/climate/CWEEDS/). Run
  // this before "Update Climate Engineering"/"Use Climate Engineering"
  // above, which is what actually reads the file.
  putAction("SetClimateEngineeringFilename", (args) -> {
    if (args.length < 2) { printError("SetClimateEngineeringFilename <name>"); return; }
    STATION.setClimateEngineeringFilename(args[1]);
  });

  // STATION.city (station.pde) is otherwise only ever set by clicking a
  // station marker on the map (STATION.setCity(...), mouseClicked.pde,
  // once per dataset's own marker-click handler) - there's no mouse to
  // click from a script, so this is the scripted equivalent, usable
  // after ANY SetLatLon move regardless of which dataset is active.
  //
  // Without this, a scripted SetLatLon to a real relocation (e.g.
  // Montreal or Vancouver, starting from Toronto's own hardcoded
  // startup default) correctly re-derives everything the move itself
  // drives - STATION's lon/lat, terrain, and, for NAEFS specifically,
  // STATION.naefsForecastFilename (findNAEFSNearestStation(),
  // updateNAEFS.pde, gated on reloadClimateDataIfStationMovedAway()'s
  // own "actual move" threshold - see that function's own comment) -
  // but STATION.city itself stays whatever it was before the move,
  // since no load/reload path for any dataset ever sets it on its own.
  // That's invisible for most uses (city is cosmetic almost
  // everywhere), but every sonification export filename embeds it
  // (sonificationExportFilenameStem(), exportSonificationMidi.pde), so
  // a script that moves to a new city and exports without also calling
  // this would produce files correctly computed for the new location
  // but still labelled with the old one's name.
  putAction("SetStationCity", (args) -> {
    if (args.length < 2) { printError("SetStationCity <name>"); return; }
    STATION.setCity(args[1]);
  });

  // ProjectName (globalVariables.pde) starts out as "Revision_" +
  // RunStamp - an ever-changing, per-run timestamp - unless/until a
  // project file is opened or saved under a real name
  // (fileSelected.pde's own "New ProjectName:" line). That default is
  // invisible for most uses, but every sonification export filename
  // embeds it verbatim as its own leading segment
  // (sonificationExportFilenameStem(), exportSonificationMidi.pde, and
  // every other ProjectName-based export filename in this codebase
  // besides), so a script-driven batch of exports - run back to back,
  // or across a matrix of cities/modes in CI - gets a different,
  // meaningless "Revision_<timestamp>_" prefix baked into every file's
  // own name rather than one shared, reproducible name.
  //
  // With no argument, sets ProjectName to "" (blank) - the usual ask,
  // to drop that prefix - leaving ProjectName's own trailing
  // underscore separator in place rather than conditionally removing
  // it too (every export's own filename-building code already appends
  // "_" unconditionally after ProjectName, so a blank ProjectName still
  // shows up as one leading underscore, e.g.
  // "_NAEFS Forecast_Toronto_..." instead of "Revision_20261219_16_
  // NAEFS Forecast_Toronto_..."). With an argument, sets it to that
  // value instead, the same effect opening/saving a project under that
  // name would have on every export filename that reads ProjectName.
  putAction("SetProjectName", (args) -> {
    ProjectName = (args.length < 2) ? "" : args[1];
  });

  putAction("Update Climate Archive", () -> {
    currentDataSource = dataID_climateArchive;

    climateArchiveShouldLoad = true;
    updateClimateArchive();
  });

  putAction("Update Ensemble Observation", () -> {
    currentDataSource = dataID_ensembleObservation;

    ensembleObservationShouldLoad = true;
    update_ensembleObservation(TIME.year, TIME.month, TIME.day, TIME.hour);
  });

  putAction("Update NAEFS Forecast", () -> {
    currentDataSource = dataID_ensembleForecast;

    naefsForecastShouldLoad = true;
    update_NAEFS(TIME.year, TIME.month, TIME.day, TIME.hour);
  });



  putAction("Use Climate Typical Year", () -> {
    currentDataSource = dataID_climateTypicalYear;

    climateTypicalYearShouldLoad = true;
    update_climateTypicalYear();

    view_changed();
    WORLD.revise();
    STUDY.revise();
    UI_rollout.revise();
    UI_caseBar.revise();

    WORLD.hideAllMarkersAndLabels();
    WORLD.climateTypicalYearDisplayAll = 1;
    WORLD.climateTypicalYearDisplayNear = true;
  });

  putAction("Use Climate Engineering", () -> {
    currentDataSource = dataID_climateEngineering;

    climateEngineeringShouldLoad = true;
    update_climateEngineering();

    view_changed();
    WORLD.revise();
    STUDY.revise();
    UI_rollout.revise();
    UI_caseBar.revise();

    WORLD.hideAllMarkersAndLabels();
    WORLD.climateEngineeringDisplayAll = 1;
    WORLD.climateEngineeringDisplayNear = true;
  });

  putAction("Use Climate Archive", () -> {
    currentDataSource = dataID_climateArchive;

    climateArchiveShouldLoad = true;
    updateClimateArchive();

    view_changed();
    WORLD.revise();
    STUDY.revise();
    UI_rollout.revise();
    UI_caseBar.revise();

    WORLD.hideAllMarkersAndLabels();
    WORLD.climateArchiveDisplayAll = 1;
    WORLD.climateArchiveDisplayNear = true;
  });

  putAction("Use Ensemble Observation", () -> {
    currentDataSource = dataID_ensembleObservation;
    STUDY.daysMergedCount = 1;

    ensembleObservationShouldLoad = true;
    update_ensembleObservation(TIME.year, TIME.month, TIME.day, TIME.hour);

    view_changed();
    WORLD.revise();
    STUDY.revise();
    UI_rollout.revise();
    UI_caseBar.revise();

    WORLD.hideAllMarkersAndLabels();
    WORLD.ensembleObservationDisplayAll = 1;
    WORLD.ensembleObservationDisplayNear = true;
  });

  putAction("Use NAEFS Forecast", () -> {
    currentDataSource = dataID_ensembleForecast;
    STUDY.daysMergedCount = 1;

    naefsForecastShouldLoad = true;
    update_NAEFS(TIME.year, TIME.month, TIME.day, TIME.hour);

    WIN3D.revise();
    STUDY.revise();
    UI_rollout.revise();
    UI_caseBar.revise();

    WORLD.hideAllMarkersAndLabels();
    WORLD.naefsForecastDisplayAll = 1;
    WORLD.naefsForecastDisplayNear = true;
  });

  // grib2_solarchvision's own exported XML ("Collection of Forecasts" -
  // GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md) - unlike every "Use X" action
  // above, there's no fixed per-station/per-date path to derive on its own
  // (NAEFS's 539-station list has no equivalent here yet - see
  // input/coordinates/GRIB2.txt's 3 fixed stations), so this one takes the
  // file to load as its own argument instead. currentDataSource is set to
  // the SAME dataID_ensembleForecast id NAEFS uses (not a new id), and the
  // data goes into the same ensembleForecastValues/Flags arrays, so every
  // post-processing step already written against that id (setDataFlags,
  // postProcess_fillGaps, the solar-forecast calcs, etc.) keeps working
  // unchanged. Marker/label display for these stations isn't built yet, so
  // this leaves WORLD's marker-visibility flags untouched for now (phase 1).
  // Unlike every putAction above, this one is deliberately dual-mode: with
  // a filename argument (console/RUN=, same as every other scripted
  // action here) it loads straight away; with none (a plain menu click)
  // it opens the same "Select a Collection of Forecasts file to open:"
  // dialog Import OBJ/IFC/etc. use for themselves (selectFile_
  // UseCollectionOfForecasts(), fileSelected.pde) and the dialog's own
  // callback calls useCollectionOfForecasts() right back - one shared
  // helper either way, so the UI and the command line always do exactly
  // the same thing once a filename is in hand.
  putAction("Use Collection of Forecasts", (args) -> {
    if (args.length < 2) { selectFile_UseCollectionOfForecasts(); return; }
    useCollectionOfForecasts(args[1]);
  });

  putAction("Active Shade", () -> {
    WIN3D.impactTypeIndex = Impact_ACTIVE;

    GlobalSolar_rebuild_array = true;
    VertexSolar_rebuild_array = true;

    view_changed();
  });

  putAction("Passive Shade", () -> {
    WIN3D.impactTypeIndex = Impact_PASSIVE;

    GlobalSolar_rebuild_array = true;
    VertexSolar_rebuild_array = true;

    view_changed();
  });

  putAction("Shade Surface Wire", () -> {
    WIN3D.shadingMode = SHADE.Surface_Wire;
    allFaces.displayEdges = true; //<<<<<<<<<<<<<<<

    view_changed();
  });

  putAction("Shade Surface White", () -> {
    WIN3D.shadingMode = SHADE.Surface_White;

    view_changed();
  });

  putAction("Shade Surface Materials", () -> {
    WIN3D.shadingMode = SHADE.Surface_Materials;

    view_changed();
  });

  putAction("Shade Global Solar", () -> {
    WIN3D.shadingMode = SHADE.Global_Solar;

    GlobalSolar_rebuild_array = true;

    view_changed();
  });

  putAction("Shade Vertex Solar", () -> {
    WIN3D.shadingMode = SHADE.Vertex_Solar;

    VertexSolar_rebuild_array = true;
    GlobalSolar_rebuild_array = true; // also update global to render the sky

    view_changed();
  });

  putAction("Shade Vertex Solid", () -> {
    WIN3D.shadingMode = SHADE.Vertex_Solid;

    view_changed();
  });

  putAction("Shade Vertex Elevation", () -> {
    WIN3D.shadingMode = SHADE.Vertex_Elevation;

    view_changed();
  });

  putAction("Shade Face Area", () -> {
    WIN3D.shadingMode = SHADE.Face_Area;

    view_changed();
  });

  putAction("Shade Face Phase Ratio", () -> {
    WIN3D.shadingMode = SHADE.Face_PhaseRatio;

    view_changed();
  });

  putAction("Shade Face Phase Ratio Overlay", () -> { // same per-face coloring as "Shade Face Phase Ratio" above, just painted onto the original, un-shrunk polygon instead of the true as-built (phase-ratio-scaled) one - shade.pde's own SHADE.Face_PhaseRatioOverlay comment
    WIN3D.shadingMode = SHADE.Face_PhaseRatioOverlay;

    view_changed();
  });

  putAction("Shade Viewport", () -> {
    ShadeViewport();
  });

  putAction("Unshade Viewport", () -> {
    // dismissShading() (shadeViewport3D.pde) - the same call the Esc
    // cascade in solarchvision_bim.pde makes - already forces its own
    // repaint (view_changed()), so there's nothing else to do here.
    dismissShading();
  });

  putAction("Prebake Viewport", () -> {
    preBakeViewport();
  });

  putAction("Show/Hide Terrain Mesh", () -> {
    Terrain.displaySurface = !Terrain.displaySurface;

    view_changed();
  });

  putAction("Show/Hide Terrain Texture", () -> {
    Terrain.displayTexture = !Terrain.displayTexture;

    view_changed();
  });

  putAction("Show/Hide Terrain Vertices", () -> {
    Terrain.displayPoints = !Terrain.displayPoints;

    view_changed();
  });

  putAction("Show/Hide Terrain Depth", () -> {
    Terrain.displayDepth = !Terrain.displayDepth;

    view_changed();
  });

  putAction("Show/Hide Vertices", () -> {
    allPoints.displayAll = !allPoints.displayAll;

    view_changed();
  });

  putAction("Show/Hide Edges", () -> {
    allFaces.displayEdges = !allFaces.displayEdges;

    view_changed();
  });

  putAction("Show/Hide Normals", () -> {
    allFaces.showNormalLines = !allFaces.showNormalLines;

    view_changed();
  });

  putAction("Show/Hide Leaves", () -> {
    allModel1Ds.displayLeaves = !allModel1Ds.displayLeaves;

    view_changed();
  });

  putAction("Show/Hide Model1Ds", () -> {
    allModel1Ds.displayAll = !allModel1Ds.displayAll;
    allModel1Ds.displayLeaves = allModel1Ds.displayAll; // <<<<<<

    view_changed();
  });

  putAction("Show/Hide Model2Ds", () -> {
    allModel2Ds.displayAll = !allModel2Ds.displayAll;

    view_changed();
  });

  putAction("Show/Hide Polylines", () -> {
    allPolylines.displayAll = !allPolylines.displayAll;

    view_changed();
  });

  putAction("Show/Hide Faces", () -> {
    allFaces.displayAll = !allFaces.displayAll;

    view_changed();
  });

  putAction("Show/Hide Solids", () -> {
    allSolids.displayAll = !allSolids.displayAll;

    view_changed();
  });

  putAction("Show/Hide Sections", () -> {
    allSections.displayAll = !allSections.displayAll;

    view_changed();
  });

  putAction("Show/Hide Cameras", () -> {
    allCameras.displayAll = !allCameras.displayAll;

    view_changed();
  });

  putAction("Show/Hide Sky", () -> {
    Sky3D.displaySurface = !Sky3D.displaySurface;

    view_changed();
  });

  putAction("Show/Hide Sun Grid", () -> {
    Sun3D.displayGrid = !Sun3D.displayGrid;

    view_changed();
  });

  putAction("Show/Hide Sun Path", () -> {
    Sun3D.displayPath = !Sun3D.displayPath;

    view_changed();
  });

  putAction("Show/Hide Sun Pattern", () -> {
    Sun3D.displayPattern = !Sun3D.displayPattern;

    view_changed();
  });

  putAction("Show/Hide Sun Surface", () -> {
    Sun3D.displaySurface = !Sun3D.displaySurface;

    view_changed();
  });

  putAction("Show/Hide Moon Surface", () -> {
    Moon3D.displaySurface = !Moon3D.displaySurface;

    view_changed();
  });

  putAction("Show/Hide Planets", () -> {
    AllPlanets3D.display = !AllPlanets3D.display;

    view_changed();
  });

  putAction("Show/Hide Earth Surface", () -> {
    Earth3D.displaySurface = !Earth3D.displaySurface;

    view_changed();
  });

  putAction("Show/Hide Troposphere", () -> {
    Tropo3D.displaySurface = !Tropo3D.displaySurface;

    view_changed();
    WORLD.revise();
  });

  putAction("Show/Hide Solar Section", () -> {
    allSolarImpacts.displayImage = !allSolarImpacts.displayImage;

    view_changed();
  });

  putAction("Show/Hide Solid Section", () -> {
    allSolidImpacts.displayImage = !allSolidImpacts.displayImage;

    view_changed();
  });

  putAction("Show/Hide Selected Solids", () -> {
    Select3D.solidDisplayEdges = !Select3D.solidDisplayEdges;

    view_changed();
  });

  putAction("Show/Hide Selected Sections", () -> {
    Select3D.sectionDisplayEdges = !Select3D.sectionDisplayEdges;

    view_changed();
  });

  putAction("Show/Hide Selected Cameras", () -> {
    Select3D.cameraDisplayFrustum = !Select3D.cameraDisplayFrustum;

    view_changed();
  });

  putAction("Show/Hide Selected Terrain Vertices", () -> {
    Select3D.terrainDisplayVertices = !Select3D.terrainDisplayVertices;

    view_changed();
  });

  putAction("Show/Hide Wind Flow", () -> {
    allWindFlows.displayAll = !allWindFlows.displayAll;

    view_changed();
  });

  putAction("Show/Hide Selected Faces", () -> {
    Select3D.faceDisplayEdges = !Select3D.faceDisplayEdges;

    view_changed();
  });

  putAction("Show/Hide Selected Faces Vertex Count", () -> {
    Select3D.faceDisplayVertexSelection = !Select3D.faceDisplayVertexSelection;

    view_changed();
  });

  putAction("Show/Hide Selected Polylines Vertex Count", () -> {
    Select3D.polylineDisplayVertexSelection = !Select3D.polylineDisplayVertexSelection;

    view_changed();
  });

  putAction("Show/Hide Selected Vertices", () -> {
    Select3D.vertexDisplayMarkers = !Select3D.vertexDisplayMarkers;

    view_changed();
  });

  // Named "...Polylines Vertices" (matching polylineDisplayVertices'
  // own field name), not the bare "Show/Hide Selected Polylines" this
  // used to be registered under - that exact caption collided with the
  // Modify menu's own "Hide/Unhide Selected Polylines" (a geometry
  // visibility change, Modify3D.changeVisibilityPolylines_Selection()),
  // the identical bug CommandRegistryTest.java was written to catch for
  // "Hide Selected Faces" - but the Faces pair avoided it by using
  // distinct captions ("...Faces Edges" for the overlay) from the
  // start, so CommandRegistryTest's duplicate-key scan (which only
  // flags the SAME caption registered twice) never saw this one: there
  // was only ONE putAction for "Hide Selected Polylines" (this one),
  // silently serving both menu items - the Modify menu's own entry was
  // never actually missing, just invisibly bound to the wrong handler.
  putAction("Show/Hide Selected Polylines Vertices", () -> {
    Select3D.polylineDisplayVertices = !Select3D.polylineDisplayVertices;

    view_changed();
  });

  putAction("Show/Hide Selected REF Pivot", () -> {
    Select3D.pivotDisplayReference = !Select3D.pivotDisplayReference;

    view_changed();
  });

  putAction("Show/Hide Selected Group Pivot", () -> {
    Select3D.groupDisplayPivot = !Select3D.groupDisplayPivot;

    view_changed();
  });

  putAction("Show/Hide Selected Group Edges", () -> {
    Select3D.groupDisplayEdges = !Select3D.groupDisplayEdges;

    view_changed();
  });

  putAction("Show/Hide Selected Group Box", () -> {
    Select3D.groupDisplayBox = !Select3D.groupDisplayBox;

    view_changed();;
  });

  putAction("Show/Hide Selected 2D Edges", () -> {
    Select3D.model2DDisplayBounds = !Select3D.model2DDisplayBounds;

    view_changed();
  });

  putAction("Show/Hide Modifier Bounding Box", () -> {
    Select3D.modifierDisplayBoundingBox = !Select3D.modifierDisplayBoundingBox;

    view_changed();
  });

  putAction("Show/Hide Selected 1D Edges", () -> {
    Select3D.model1DDisplayBounds = !Select3D.model1DDisplayBounds;

    view_changed();
  });

  putAction("Show/Hide Ensemble Observation Stations", () -> {
    WORLD.ensembleObservationDisplayAll = (WORLD.ensembleObservationDisplayAll + 1) % 2;

    WORLD.revise();
  });

  putAction("Show/Hide Ensemble Observation Nearest", () -> {
    WORLD.ensembleObservationDisplayNear = !WORLD.ensembleObservationDisplayNear;

    WORLD.revise();
  });

  putAction("Show/Hide NAEFS Forecast Stations", () -> {
    WORLD.naefsForecastDisplayAll = (WORLD.naefsForecastDisplayAll + 1) % 2;

    WORLD.revise();
  });

  putAction("Show/Hide NAEFS Forecast Nearest", () -> {
    WORLD.naefsForecastDisplayNear = !WORLD.naefsForecastDisplayNear;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Engineering Stations", () -> {
    WORLD.climateEngineeringDisplayAll = (WORLD.climateEngineeringDisplayAll + 1) % 2;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Engineering Nearest", () -> {
    WORLD.climateEngineeringDisplayNear = !WORLD.climateEngineeringDisplayNear;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Archive Stations", () -> {
    WORLD.climateArchiveDisplayAll = (WORLD.climateArchiveDisplayAll + 1) % 2;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Archive Nearest", () -> {
    WORLD.climateArchiveDisplayNear = !WORLD.climateArchiveDisplayNear;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Typical Year Stations", () -> {
    WORLD.climateTypicalYearDisplayAll = (WORLD.climateTypicalYearDisplayAll + 1) % 2;

    WORLD.revise();
  });

  putAction("Show/Hide Climate Typical Year Nearest", () -> {
    WORLD.climateTypicalYearDisplayNear = !WORLD.climateTypicalYearDisplayNear;

    WORLD.revise();
  });

  putAction("1D-Tree", () -> {
    UI_setTo_Create_allModel1Ds();
  });

  putAction("2D-Tree", () -> {
    UI_setTo_Create_Tree();
  });

  putAction("Person", () -> {
    UI_setTo_Create_Person();
  });

  putAction("Point", () -> {
    UI_setTo_Create_Vertex();
  });

  putAction("Polyline", () -> {
    UI_setTo_Create_Polyline();
  });

  putAction("Spline", () -> {
    UI_setTo_Create_Spline();
  });

  putAction("Arc", () -> {
    UI_setTo_Create_Arc();
  });

  putAction("Surface", () -> {
    UI_setTo_Create_Face();
  });

  // Menu labels name the actual shape each n value (add_ParametricSurface's
  // own switch, create3D.pde) produces, rather than the old plain
  // "Parametric 1".."Parametric 6" numbering - the n values themselves
  // (passed straight through to UI_setTo_Create_Parametric() and from
  // there to the "Parametric n=?" script command) are unchanged, so
  // existing saved scripts/files that reference n directly still work.
  putAction("Dome Surface", () -> { // n=1: z = cos(0.5*u*pi)*cos(0.5*v*pi) - bulges up in the middle, pinches to zero along all four edges
    UI_setTo_Create_Parametric(1);
  });

  putAction("Egg-Crate Surface", () -> { // n=2: z = 0.5*sin(u*pi)*sin(v*pi) - four alternating bumps/dips, the classic textbook "egg-crate" ripple
    UI_setTo_Create_Parametric(2);
  });

  putAction("Saddle Surface", () -> { // n=3: z = u*v - a hyperbolic paraboloid
    UI_setTo_Create_Parametric(3);
  });

  putAction("Monkey Saddle", () -> { // n=15: z = u^3 - 3uv^2 - the classic 3-valley/3-ridge generalization of n=3 Saddle Surface's own 2-valley/2-ridge shape
    UI_setTo_Create_Parametric(15);
  });

  putAction("Scherk's Surface", () -> { // n=16: z = ln(cos(y)/cos(x)) - a genuine minimal surface (zero mean curvature), the classic single tile of Scherk's 1834 doubly-periodic surface
    UI_setTo_Create_Parametric(16);
  });

  putAction("Enneper Surface", () -> { // n=21: the classic Enneper-Weierstrass minimal surface (another genuine zero-mean-curvature surface, same family as n=16 Scherk's Surface, but a single self-intersecting ruffled square rather than a periodic tile) - User3D.creatorEnneperExtent controls how far out the classic unbounded parameters run before being remapped onto this shape's own -1..1 u/v domain, and so how pronounced the self-intersecting ruffles are
    UI_setTo_Create_Parametric(21);
  });

  putAction("Double Cone", () -> { // n=22: x=v, y=v*cos(u*pi), z=v*sin(u*pi) - two cones joined tip to tip at a shared apex (v=0); ported from archmoj/3dx-maxscript's Mesh-C2.3dx preset
    UI_setTo_Create_Parametric(22);
  });

  putAction("Rounded Barrel", () -> { // n=23: x=v*2, y=(1/(1+x^2))*cos(u*pi), z=(1/(1+x^2))*sin(u*pi) - widest at the middle, tapering smoothly toward both ends without reaching zero; ported from archmoj/3dx-maxscript's Mesh-D1.3dx preset
    UI_setTo_Create_Parametric(23);
  });

  putAction("Pinched Hourglass", () -> { // n=24: x=v*2, y=(1-(1/(1+x^2)))*cos(u*pi), z=(1-(1/(1+x^2)))*sin(u*pi) - pinched to a point at the middle, widening smoothly toward both ends - the exact complement of n=23 Rounded Barrel; ported from archmoj/3dx-maxscript's Mesh-D2.3dx preset
    UI_setTo_Create_Parametric(24);
  });

  putAction("Twisted Paraboloid", () -> { // n=25: a paraboloid bowl given a position-dependent swirling twist; User3D.creatorTwistPower controls how steep the swirl is - 1 is archmoj/3dx-maxscript's Box_F.3dx preset, 2 is its own steeper Box_E.3dx variant
    UI_setTo_Create_Parametric(25);
  });

  putAction("Morphing Superellipse Volcano", () -> { // n=26: stacked superellipse rings that morph from round to square as they rise, tracing a fluted volcano shape; ported from archmoj/3dx-maxscript's ROH.3dx preset
    UI_setTo_Create_Parametric(26);
  });

  putAction("Quartic Double Saddle", () -> { // n=27: z=(u^2-v^2)^2 - zero along both diagonals, rising to a max of 1 at the middle of each straight edge; ported from archmoj/3dx-maxscript's Mesh-A5.3dx preset
    UI_setTo_Create_Parametric(27);
  });

  putAction("Product-Sine Ripple", () -> { // n=28: z=sin(u*v*PI)/2 - a single diagonal-running ripple crest; ported from archmoj/3dx-maxscript's Mesh-B3.3dx preset
    UI_setTo_Create_Parametric(28);
  });

  putAction("Lissajous Pillow", () -> { // n=29: x=cos(u*PI)+cos(v*PI), y=cos(v*PI)-cos(u*PI), z=cos((u+v)*PI) - a rounded Lissajous lobe pattern; ported from archmoj/3dx-maxscript's Box-B.3dx/Mesh-F3.3dx/Sphere_A.3dx/Morph-03.3dx presets (all four share this one formula)
    UI_setTo_Create_Parametric(29);
  });

  putAction("Four-Spike Crater", () -> { // n=30: z=|u|^2*|v|^2 - a flat plate rising to four symmetric corner spikes; ported from archmoj/3dx-maxscript's Mesh-A2.3dx preset
    UI_setTo_Create_Parametric(30);
  });

  putAction("Tetra Wave Surface", () -> { // n=4: z = cos((u+v)*pi) - renamed from "Diagonal Wave Surface" - its own diagonal ripples pass through 4 of a cube's alternating (tetrahedral) vertices, (+-1,+-1,+-1)
    UI_setTo_Create_Parametric(4);
  });

  putAction("Tetra Sphere", () -> { // n=5: same formula as n=4, projected onto a unit sphere - renamed from "Wavy Sphere" - those same 4 tetrahedral vertices land exactly on a regular tetrahedron inscribed in the sphere
    UI_setTo_Create_Parametric(5);
  });

  putAction("Grid Sphere", () -> { // n=6: x/y/z driven asymmetrically by u and v then projected onto a unit sphere - renamed from "Twisted Sphere", which didn't match the shape's own regular crossing-grid pattern
    UI_setTo_Create_Parametric(6);
  });

  putAction("Torus", () -> { // n=7: standard torus parametrization, ring sized separately by User3D.creatorTorusOuterRadius/creatorTorusInnerRadius
    UI_setTo_Create_Parametric(7);
  });

  putAction("Torus Knot", () -> { // n=19: a solid tube swept (with an actual local Frenet-style frame, not just a flat radial/z offset) around a (p,q) torus-knot centerline - User3D.creatorTorusKnotP/Q pick the winding counts, creatorTorusKnotOuterRadius/InnerRadius size the knot's own centerline path (same "outer/inner radius" idea as Torus), creatorTorusKnotTubeRadius sizes the solid strand itself
    UI_setTo_Create_Parametric(19);
  });

  putAction("Supertoroid", () -> { // n=20: n=7 Torus's own formula generalized with a signed-power ("superellipse") exponent on both the tube's minor profile (User3D.creatorSupertoroidTubeRoundness) and the ring's major profile (creatorSupertoroidRingRoundness) - both default to 1, which reduces exactly back to an ordinary Torus
    UI_setTo_Create_Parametric(20);
  });

  putAction("Seashell", () -> { // n=18: a direct generalization of n=7 Torus's own tube-swept-around-a-ring mechanism, except the ring is a logarithmic spiral that grows outward from a true point (both radii ramp down to 0 at the apex, same "closes to a point" idea as Torus's own creatorTorusInnerRadius=0) instead of closing back on itself, with the apex held near z=0 on top and the wide body whorl (sized by User3D.creatorSeashellOuterRadius/creatorSeashellInnerRadius) descending below it
    UI_setTo_Create_Parametric(18);
  });

  putAction("Hyperbolic Disc", () -> { // n=8: z = x*y (same hyperbolic paraboloid as n=3 Saddle Surface), swept over a circular (polar u=radius, v=angle) footprint instead of Saddle's square one
    UI_setTo_Create_Parametric(8);
  });

  putAction("Paraboloid Dome", () -> { // n=9: z = 2 - 2*r^2, same polar (radius/angle) footprint as n=8 Hyperbolic Disc - renamed from "Paraboloid Dish" once it was flipped (apex at r=0, dipping down toward the rim; the rim sits at exactly z=0 so the dome lands on the ground by default, regardless of rz)
    UI_setTo_Create_Parametric(9);
  });

  putAction("Hyperboloid of Revolution", () -> { // n=10: r(v) = sqrt(1+v^2) traced around a full circle (u) - the Shukhov-tower/cooling-tower shell profile
    UI_setTo_Create_Parametric(10);
  });

  putAction("Helicoid", () -> { // n=11: a spiral ramp - radius u (-1..1, both signs) swept through an angle tied to height v, winding HELICOID_TURNS full turns
    UI_setTo_Create_Parametric(11);
  });

  putAction("Catenoid", () -> { // n=12: r(v) = cosh(v) traced around a full circle (u) - the soap-film-between-two-rings minimal surface, same layout as n=10 Hyperboloid of Revolution
    UI_setTo_Create_Parametric(12);
  });

  putAction("Conoid", () -> { // n=13: a ruled surface between a straight rail on the south side and a half-circle on the north side
    UI_setTo_Create_Parametric(13);
  });

  putAction("Tractricoid", () -> { // n=14: the revolution of a tractrix - a trumpet/horn shape (pseudosphere) with constant negative curvature, the rim sitting at exactly z=0
    UI_setTo_Create_Parametric(14);
  });

  putAction("Dini's Surface", () -> { // n=17: n=14 Tractricoid's own pseudosphere profile wound into a helical twist (z falls with theta, negated so the rim stays at z=0 and the horn descends), the same "surface of revolution to spiral" idea as n=11 Helicoid is to a flat ramp
    UI_setTo_Create_Parametric(17);
  });

  putAction("Pyramid", () -> {
    UI_setTo_Create_Pyramid();
  });

  putAction("Plane", () -> {
    UI_setTo_Create_Plane();
  });

  putAction("Polygon", () -> {
    UI_setTo_Create_Polygon();
  });

  putAction("Extrude", () -> {
    UI_setTo_Create_Extrude();
  });

  putAction("Crown", () -> { // formerly "Hyper" - renamed so it stops reading as related to Hyperbolic Disc/Hyperboloid of Revolution, which it isn't
    UI_setTo_Create_Crown();
  });

  putAction("House3", () -> {
    UI_setTo_Create_House3();
  });

  putAction("House2", () -> {
    UI_setTo_Create_House2();
  });

  putAction("House1", () -> {
    UI_setTo_Create_House1();
  });

  putAction("Box", () -> {
    UI_setTo_Create_Box();
  });

  putAction("Icosahedron", () -> {
    UI_setTo_Create_Icosahedron();
  });

  putAction("Octahedron", () -> {
    UI_setTo_Create_Octahedron();
  });

  putAction("Tetrahedron", () -> {
    UI_setTo_Create_Tetrahedron();
  });

  putAction("Dodecahedron", () -> {
    UI_setTo_Create_Dodecahedron();
  });

  putAction("Sphere", () -> {
    UI_setTo_Create_Sphere();
  });

  putAction("Cylinder", () -> {
    UI_setTo_Create_Cylinder();
  });

  putAction("Cone", () -> {
    UI_setTo_Create_Cone();
  });

  putAction("Cushion", () -> {
    UI_setTo_Create_Cushion();
  });

  putAction("Drop on LandSurface", () -> {
    UI_setTo_Modify_Drop(0);

    Drop3D.selection();
  });

  putAction("Drop on ModelSurface (Down)", () -> {
    UI_setTo_Modify_Drop(1);

    Drop3D.selection();
  });

  putAction("Drop on ModelSurface (Up)", () -> {
    UI_setTo_Modify_Drop(2);

    Drop3D.selection();
  });

  putAction("Get dX", () -> {
    UI_setTo_Modify_GetLength(0);
  });

  putAction("Get dY", () -> {
    UI_setTo_Modify_GetLength(1);
  });

  putAction("Get dZ", () -> {
    UI_setTo_Modify_GetLength(2);
  });

  putAction("Get dXYZ", () -> {
    UI_setTo_Modify_GetLength(3);
  });

  putAction("Get dXY", () -> {
    UI_setTo_Modify_GetLength(4);
  });

  putAction("MoveX", () -> {
    UI_setTo_Modify_Move(0);
  });

  putAction("MoveY", () -> {
    UI_setTo_Modify_Move(1);
  });

  putAction("MoveZ", () -> {
    UI_setTo_Modify_Move(2);
  });

  putAction("Move", () -> {
    UI_setTo_Modify_Move(3);
  });

  putAction("ScaleX", () -> {
    UI_setTo_Modify_Scale(0);
  });

  putAction("ScaleY", () -> {
    UI_setTo_Modify_Scale(1);
  });

  putAction("ScaleZ", () -> {
    UI_setTo_Modify_Scale(2);
  });

  putAction("Scale", () -> {
    UI_setTo_Modify_Scale(3);
  });

  putAction("PowerX", () -> {
    UI_setTo_Modify_Power(0);
  });

  putAction("PowerY", () -> {
    UI_setTo_Modify_Power(1);
  });

  putAction("PowerZ", () -> {
    UI_setTo_Modify_Power(2);
  });

  putAction("Power", () -> {
    UI_setTo_Modify_Power(3);
  });

  putAction("RotateX", () -> {
    UI_setTo_Modify_Rotate(0);
  });

  putAction("RotateY", () -> {
    UI_setTo_Modify_Rotate(1);
  });

  putAction("RotateZ", () -> {
    UI_setTo_Modify_Rotate(2);
  });

  putAction("Rotate", () -> {
    UI_setTo_Modify_Rotate(2);
  });

  putAction("Skew", () -> {
    UI_setTo_Modify_Skew();
  });

  putAction("Twist", () -> {
    UI_setTo_Modify_Twist();
  });

  putAction("Bend", () -> {
    UI_setTo_Modify_Bend();
  });

  putAction("Pivot", () -> {
    UI_setTo_Modify_Pivot(0);
  });

  putAction("Pick Pivot", () -> {
    UI_setTo_Modify_Pivot(1);
  });

  putAction("Assign Pivot", () -> {
    UI_setTo_Modify_Pivot(2);
  });

  putAction("Save Current ReferenceBox", () -> {
    Select3D.save_current_BoundingBox();
  });

  putAction("Reset Saved ReferenceBox", () -> {
    Select3D.apply_saved_BoundingBox();

    view_changed();
  });

  putAction("Use Selection ReferenceBox", () -> {
    Select3D.calculate_BoundingBox();

    view_changed();
  });

  putAction("Use Origin ReferenceBox", () -> {
    Select3D.apply_origin_ReferenceBox();

    view_changed();
  });

  putAction("Begin New Group at Origin", () -> {
    beginScene3DChange();

    allGroups.beginNewGroup(0, 0, 0, 1, 1, 1, 0, 0, 0);

    Select3D.groupSelection = new int [1];
    Select3D.groupSelection[0] = allGroups.num - 1;

    endScene3DChange();
  });

  putAction("Begin New Group at Pivot", () -> {
    beginScene3DChange();

    allGroups.beginNewGroup(
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentX][0],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentY][1],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentZ][2],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentX][3],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentY][4],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentZ][5],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentX][6],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentY][7],
      Select3D.BoundingBox[1 + Select3D.pivotAlignmentZ][8]
    );

    Select3D.groupSelection = new int [1];
    Select3D.groupSelection[0] = allGroups.num - 1;

    endScene3DChange();
  });

  putAction("Solid", () -> {
    UI_setTo_Create_Solid();
  });

  putAction("Section", () -> {
    UI_setTo_Create_Section();
  });

  putAction("Camera", () -> {
    UI_setTo_Create_Camera();
  });

  putAction("Viewport >> Camera", () -> {
    float Camera_pX = WIN3D.positionX;
    float Camera_pY = WIN3D.positionY;
    float Camera_pZ = WIN3D.positionZ;
    float Camera_pT = WIN3D.positionStep;
    float Camera_rX = WIN3D.rotationX;
    float Camera_rY = WIN3D.rotationY;
    float Camera_rZ = WIN3D.rotationZ;
    float Camera_rT = WIN3D.rotationStep;
    float Camera_zoom = WIN3D.zoom;

    int Camera_type = WIN3D.projectionTypeIndex;

    allCameras.create(Camera_pX, Camera_pY, Camera_pZ, Camera_pT, Camera_rX, Camera_rY, Camera_rZ, Camera_rT, Camera_zoom, Camera_type);

    WIN3D.currentCameraIndex = allCameras.num - 1;
    WIN3D.apply_currentCameraIndex();
    modify_Viewport_Title();

    view_changed();

    UI_toolBar.revise();
  });

  putAction("Camera >> Viewport", () -> {
    allCameras.set_posX(0, allCameras.get_posX(WIN3D.currentCameraIndex));
    allCameras.set_posY(0, allCameras.get_posY(WIN3D.currentCameraIndex));
    allCameras.set_posZ(0, allCameras.get_posZ(WIN3D.currentCameraIndex));
    allCameras.set_posT(0, allCameras.get_posT(WIN3D.currentCameraIndex));
    allCameras.set_rotX(0, allCameras.get_rotX(WIN3D.currentCameraIndex));
    allCameras.set_rotY(0, allCameras.get_rotY(WIN3D.currentCameraIndex));
    allCameras.set_rotZ(0, allCameras.get_rotZ(WIN3D.currentCameraIndex));
    allCameras.set_rotT(0, allCameras.get_rotT(WIN3D.currentCameraIndex));
    allCameras.set_zoom(0, allCameras.get_zoom(WIN3D.currentCameraIndex));
    allCameras.set_type(0, allCameras.get_type(WIN3D.currentCameraIndex));

    WIN3D.currentCameraIndex = 0;
    modify_Viewport_Title();

    view_changed();

    UI_toolBar.revise();
  });

  putAction("Next Camera", () -> {
    WIN3D.currentCameraIndex += 1;
    if (WIN3D.currentCameraIndex > allCameras.num - 1) WIN3D.currentCameraIndex = 0;
    WIN3D.apply_currentCameraIndex();
    modify_Viewport_Title();
    view_changed();
  });

  putAction("Previous Camera", () -> {
    WIN3D.currentCameraIndex -= 1;
    // Pre-existing bug, found (not introduced) while testing this move:
    // the original "allCameras.num - 1" wrap-around assumes at least one
    // camera exists - with zero cameras in the scene it computes -1, not
    // a valid index, which crashes downstream (model2Ds.pde,
    // ArrayIndexOutOfBoundsException) the next time anything renders.
    // Confirmed via `git show` that this exact line, unchanged, already
    // existed before this file started reusing it as an action -
    // clamping to 0 here rather than leaving it as still-latent.
    if (WIN3D.currentCameraIndex < 0) WIN3D.currentCameraIndex = max(0, allCameras.num - 1);
    WIN3D.apply_currentCameraIndex();
    modify_Viewport_Title();
    view_changed();
  });

  putAction("Toggle Impact Type", () -> {
    WIN3D.impactTypeIndex = (WIN3D.impactTypeIndex + 1) % numberOfImpactVariations;
    GlobalSolar_rebuild_array = true;
    VertexSolar_rebuild_array = true;
    WIN3D.showSolarImpactOverride = true;
    view_changed();
  });

  // These two bodies' names used to be swapped (a real bug, not just a
  // naming quirk): in Perspective (put_3DViewport(), viewport3D.pde),
  // increasing positionZ translates the model toward Processing's
  // default eye position (which sits at a large positive Z looking
  // toward the origin), making the scene closer/bigger - i.e. really
  // zooming IN, not out. In Orthographic, Orthographic_ZOOM() sizes the
  // ortho() frustum directly off WIN3D.zoom, so shrinking zoom narrows
  // the frustum and also makes the scene bigger - again zooming IN.
  // Fixed by swapping which name each body is registered under here;
  // every call site that reaches these by name (handleCommandKey's ','/
  // '0'/'.' cases, keyboardMapBindings.pde, command/test/fxy_phase_ratio.svs)
  // was updated the same way, so no key's own physical behavior changed -
  // only the names now describe what each one actually does.
  putAction("Zoom In", () -> {
    if (WIN3D.projectionTypeIndex == 1) WIN3D.positionZ += WIN3D.positionStep * overallScale;
    else WIN3D.zoom /= pow(2.0, 0.25);
    view_changed();
  });

  putAction("Zoom Out", () -> {
    if (WIN3D.projectionTypeIndex == 1) WIN3D.positionZ -= WIN3D.positionStep * overallScale;
    else WIN3D.zoom *= pow(2.0, 0.25);
    view_changed();
  });

  putAction("Turn View Left", () -> {
    WIN3D.rotationZ += WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
  });

  putAction("Turn View Right", () -> {
    WIN3D.rotationZ -= WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
  });

  putAction("Turn View Up", () -> {
    WIN3D.rotationX -= WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
  });

  putAction("Turn View Down", () -> {
    WIN3D.rotationX += WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
  });

  putAction("Pan Left", () -> {
    WIN3D.positionX += WIN3D.positionStep * overallScale;
    view_changed();
  });

  putAction("Pan Right", () -> {
    WIN3D.positionX -= WIN3D.positionStep * overallScale;
    view_changed();
  });

  putAction("Pan Forward", () -> {
    WIN3D.positionY += WIN3D.positionStep * overallScale;
    view_changed();
  });

  putAction("Pan Backward", () -> {
    WIN3D.positionY -= WIN3D.positionStep * overallScale;
    view_changed();
  });

  putAction("Dolly Away From Selection", () -> {
    WIN3D.move_3DViewport_towards_Selection(2.0);
    view_changed();
  });

  putAction("Dolly Toward Selection", () -> {
    WIN3D.move_3DViewport_towards_Selection(0.5);
    view_changed();
  });

  // Unlike the fixed-step Dolly/Orbit pairs above and below, these two
  // solve the exact amount needed to frame the current selection snugly
  // - see their own definitions (viewport3D.pde) for the derivation, and
  // for why, unlike Look at Selection/Orbit/Dolly, they do nothing at
  // all when nothing is selected (a style choice for those; a hard
  // mathematical necessity for these).
  putAction("Dolly to Fit Selection", () -> {
    WIN3D.dollyToFitSelection();
    view_changed();
  });

  putAction("Zoom to Fit Selection", () -> {
    WIN3D.zoomToFitSelection();
    view_changed();
  });

  putAction("Narrow Field of View", () -> {
    WIN3D.zoom = 2 * funcs.atan_ang((1.0 / 1.1) * funcs.tan_ang(0.5 * WIN3D.zoom));
    view_changed();
  });

  putAction("Widen Field of View", () -> {
    WIN3D.zoom = 2 * funcs.atan_ang((1.1 / 1.0) * funcs.tan_ang(0.5 * WIN3D.zoom));
    view_changed();
  });

  // Tropo3D.i_Map() is now derived directly from SHADE_HOUR_ANGLE (its
  // own comment, tropo3D.pde) rather than its own independently-advanced
  // counter, so "advancing/rewinding troposphere time" is exactly
  // "Shade Next/Previous Hour" (same actions 't'/'T' - viewport3D.pde's own
  // handleCommandKey() - and Alt+Right/Left already use) - kept as their
  // own named actions (rather than removed outright) since they're both
  // documented (command/README.md) and independently reachable from the
  // command line.
  putAction("Advance Troposphere Time", () -> {
    callAction("Shade Next Hour");
  });

  putAction("Rewind Troposphere Time", () -> {
    callAction("Shade Previous Hour");
  });

  putAction("Next Impact Day", () -> {
    impactDisplayDay += 1;
    if (impactDisplayDay > STUDY.endDay) impactDisplayDay = 0;
    WIN3D.showSolarImpactOverride = true;
    sync_SHADE_DATE_ANGLE();
    view_changed();
  });

  putAction("Previous Impact Day", () -> {
    impactDisplayDay -= 1;
    if (impactDisplayDay < 0) impactDisplayDay = STUDY.endDay;
    WIN3D.showSolarImpactOverride = true;
    sync_SHADE_DATE_ANGLE();
    view_changed();
  });

  putAction("Recalculate Solar Impact", () -> {
    GlobalSolar_rebuild_array = true;
    VertexSolar_rebuild_array = true;
    view_changed();
  });

  putAction("Shade Next Hour", () -> {
    nextShadeHour();
    // Tropo3D.i_Map() tracks SHADE_HOUR_ANGLE now (its own comment,
    // tropo3D.pde), and Tropo3D.draw() is called from both viewport3D.pde and
    // viewportMap.pde (the troposphere layer shows in both the 3D viewport and
    // the world/site map) - view_changed() below only revises WIN3D, so
    // WORLD needs its own explicit revise() here too, or its own drawn
    // troposphere tile would be left showing the hour it had before this
    // step.
    WORLD.revise();
    view_changed();
  });

  putAction("Shade Previous Hour", () -> {
    previousShadeHour();
    WORLD.revise(); // see "Shade Next Hour"'s own comment just above
    view_changed();
  });

  putAction("Shade Next Day", () -> {
    nextShadeDay();
    view_changed();
  });

  putAction("Shade Previous Day", () -> {
    previousShadeDay();
    view_changed();
  });

  putAction("Nudge Closer to Selection", () -> {
    moveWin3DTowardsSelection(-0.5);
    view_changed();
  });

  putAction("Nudge Away from Selection", () -> {
    moveWin3DTowardsSelection(0.5);
    view_changed();
  });

  putAction("Orbit Up Around Selection", () -> {
    WIN3D.rotateZ_3DViewport_around_Selection(-WIN3D.rotationStep);
    view_changed();
  });

  putAction("Orbit Down Around Selection", () -> {
    WIN3D.rotateZ_3DViewport_around_Selection(WIN3D.rotationStep);
    view_changed();
  });

  putAction("Orbit Left Around Selection", () -> {
    WIN3D.rotateXY_3DViewport_around_Selection(-WIN3D.rotationStep);
    view_changed();
  });

  putAction("Orbit Right Around Selection", () -> {
    WIN3D.rotateXY_3DViewport_around_Selection(WIN3D.rotationStep);
    view_changed();
  });

  putAction("Increase Tool Parameter", () -> {
    WIN3D.incrementParameter(1);
  });

  putAction("Decrease Tool Parameter", () -> {
    WIN3D.incrementParameter(-1);
  });

  putAction("Next Layer", () -> {
    changeCurrentLayerTo((currentLayerId + 1) % allLayers.length);
    requestStudyRedraw();
  });

  putAction("Previous Layer", () -> {
    changeCurrentLayerTo((currentLayerId + allLayers.length - 1) % allLayers.length);
    requestStudyRedraw();
  });

  putAction("Next Graph Index", () -> {
    STUDY.impactGraphIndex = (STUDY.impactGraphIndex + 1) % STUDY.PLOT_IMPACTS_MODE_COUNT;
    requestStudyRedraw();
  });

  putAction("Previous Graph Index", () -> {
    STUDY.impactGraphIndex = (STUDY.impactGraphIndex - 1 + STUDY.PLOT_IMPACTS_MODE_COUNT) % STUDY.PLOT_IMPACTS_MODE_COUNT;
    requestStudyRedraw();
  });

  // -4 is the base offset (viewport2D.pde's own PLOT_SETUP_MODE_COUNT
  // comment has the full -4..8 range this wraps across - bumped from
  // -3 when plotLayoutIndex==-4 (the schedule-only, full-viewport2D-
  // space layout) was added, mirroring the exact fix PLOT_SETUP_MODE_COUNT
  // itself needed when plotLayoutIndex==-3 was added and this base
  // offset was left at -2).
  putAction("Next Plot Layout", () -> {
    STUDY.plotLayoutIndex = -4 + (4 + STUDY.plotLayoutIndex + 1) % STUDY.PLOT_SETUP_MODE_COUNT;
    requestStudyRedraw();
  });

  putAction("Previous Plot Layout", () -> {
    STUDY.plotLayoutIndex = -4 + (4 + STUDY.plotLayoutIndex - 1 + STUDY.PLOT_SETUP_MODE_COUNT) % STUDY.PLOT_SETUP_MODE_COUNT;
    requestStudyRedraw();
  });

  // Jumps straight to plotLayoutIndex == -3 (the schedule/calendar
  // layout, setupPlot_schedule()/plotGantt(), viewport2D.pde) from
  // whichever layout is currently active, rather than three
  // "Previous Plot Layout" steps from the default (0 -> -1 -> -2 -> -3)
  // - the exact sequence every script exercising this layout used to
  // need, spelled out as one direct action instead.
  putAction("Schedule & Climate/Weather Plots", () -> {
    STUDY.plotLayoutIndex = -3;
    requestStudyRedraw();
  });

  // Jumps straight to plotLayoutIndex == -4 (the schedule-ONLY layout,
  // setupPlot_schedule_full()/plotGantt(), viewport2D.pde) - same
  // one-step convenience as "Schedule & Climate/Weather Plots" just
  // above, for the sibling layout that drops the global-impact and
  // hourly panels entirely and hands plotGantt() this pane's whole
  // space instead, so a long WBS/Activity list isn't squeezed down to
  // the much smaller budget plotLayoutIndex==-3 leaves it.
  putAction("Full-Space Schedule Plot", () -> {
    STUDY.plotLayoutIndex = -4;
    requestStudyRedraw();
  });

  putAction("Toggle Impact Summary", () -> {
    STUDY.showImpactSummary = !STUDY.showImpactSummary;
    requestStudyRedraw();
  });

  // Ctrl+= / Ctrl+- (viewport2D.pde's own handleCtrlCharKey()) - the
  // same universal zoom-in/zoom-out pairing already used in just about
  // every browser and editor, echoing the plain "+"/"-" WIN3D's own
  // handleCommandKey() uses for 3D-view zoom (viewport3D.pde), just with
  // Ctrl for the Study-graph version. (Previously Ctrl+Q/Ctrl+Shift+Q -
  // moved off Q/Shift+Q since Ctrl+Q is "Quit" on many desktop apps and
  // window managers, risking an accidental app close while trying to
  // zoom a graph.) One keypress reads as one mouse-wheel "click"
  // towards/away from the graph: same runScriptLine("+StudyZoom ...")
  // path handleStudyWheel() (mouseWheel.pde) itself calls, so
  // __$STUDYZOOM__'s own clamping and pow(2.0, wheelValue) step live in
  // exactly one place either way.
  putAction("Zoom In Study", () -> {
    runScriptLine("+StudyZoom 1");
  });

  putAction("Zoom Out Study", () -> {
    runScriptLine("+StudyZoom -1");
  });

  // Plain "=" (no Ctrl) - viewport2D.pde's own handlePlainCharKey().
  // Resets both userZoom and userPanX/userPanY back to their own
  // declared defaults (viewport2D.pde, right where they're declared) -
  // the same "centered, unzoomed" view the graph starts in before any
  // scroll/drag/Ctrl+=/Ctrl+Shift+Arrow ever touches it. "=" rather than
  // "0" (which is already Camera and view navigation's own "move the
  // camera closer") or a Shift/Ctrl combo of the zoom keys above - it
  // sits right next to them on a US keyboard and reads naturally as
  // "zoom to the default (1x)".
  putAction("Reset Study View", () -> {
    STUDY.userZoom = 1;
    STUDY.userPanX = 0;
    STUDY.userPanY = 0;
    requestStudyRedraw();
  });

  // Ctrl+Shift+Arrow (viewport2D.pde's own handleCtrlCodedKey()) - reuses
  // panStudyView() (mouseDragged.pde) directly, the same function
  // handleStudyDrag() itself calls, so one keypress reads as one small
  // drag in that direction (STUDY.panKeyStep, viewport2D.pde) rather
  // than duplicating its own runScriptLine("+StudyPan ...") call here.
  // Sign convention matches an actual mouse drag in the same direction -
  // e.g. "Up" moves the content up, the same way dragging the mouse up
  // already does (handleStudyDrag()'s own dy ends up negative there too) -
  // not the opposite "viewport moves, content stays" convention some
  // other tools use.
  putAction("Pan Study Up", () -> {
    panStudyView(0, -STUDY.panKeyStep);
  });

  putAction("Pan Study Down", () -> {
    panStudyView(0, STUDY.panKeyStep);
  });

  putAction("Pan Study Left", () -> {
    panStudyView(-STUDY.panKeyStep, 0);
  });

  putAction("Pan Study Right", () -> {
    panStudyView(STUDY.panKeyStep, 0);
  });

  putAction("Increase Vertical Scale", () -> {
    STUDY.verticalUnitScale *= sqrt(2.0);
    requestStudyRedraw();
  });

  putAction("Decrease Vertical Scale", () -> {
    STUDY.verticalUnitScale *= sqrt(0.5);
    requestStudyRedraw();
  });

  putAction("Widen Join Window", () -> {
    STUDY.changeJoinDays(2);
    requestStudyRedraw();
  });

  putAction("Narrow Join Window", () -> {
    STUDY.changeJoinDays(-2);
    requestStudyRedraw();
  });

  putAction("Extend Date Range", () -> {
    STUDY.changeJEnd(1);
    requestStudyRedraw();
  });

  putAction("Shrink Date Range", () -> {
    STUDY.changeJEnd(-1);
    requestStudyRedraw();
  });

  putAction("Next Sky Scenario", () -> {
    STUDY.changeSkyScenario(1);
    requestStudyRedraw();
  });

  putAction("Previous Sky Scenario", () -> {
    STUDY.changeSkyScenario(-1);
    requestStudyRedraw();
  });

  putAction("Toggle Raw Lines", () -> {
    STUDY.showRawLines = !STUDY.showRawLines;
    requestStudyRedraw();
  });

  putAction("Toggle Statistical Ranges", () -> {
    STUDY.showStatisticalRanges = !STUDY.showStatisticalRanges;
    requestStudyRedraw();
  });

  putAction("Toggle Study Normal Lines", () -> {
    STUDY.showNormalLines = !STUDY.showNormalLines;
    requestStudyRedraw();
  });

  putAction("Toggle Probabilities", () -> {
    STUDY.showProbabilities = !STUDY.showProbabilities;
    requestStudyRedraw();
  });

  // A 7-way cycle (Absolute -> Normalized -> Overlaid -> Overlapped ->
  // Chord -> Chord3 -> Chord5 -> Absolute -> ...), now that
  // sonification.pde has 7 modes (SONIFICATION_MODE_ABSOLUTE/
  // _NORMALIZED/_OVERLAID/_OVERLAPPED/_CHORD/_CHORD3/_CHORD5 - the 4
  // swept-melody modes grouped first, then the 3 simultaneous-block-
  // chord modes, per sonificationModeIsChordLike()). Both
  // directions are kept as their
  // own named actions, reachable from the command line/scripts (e.g.
  // command/test/sonification_piano_roll.svs's own 2 capture-cycles)
  // and from Ctrl+Right/Left (handleCtrlCodedKey(), viewport2D.pde,
  // whenever STUDY.plotLayoutIndex == 9) - but, unlike most actions
  // with their own name, neither gets its own menu row: re-selecting a
  // layout you're already on is otherwise a no-op everywhere else in
  // this menu, so "Sonification Piano-Roll and Hourly Climate/Weather
  // Plots" (below) reuses that otherwise-wasted click by calling "Next
  // Sonification Visualization Mode" itself whenever it's re-run while
  // already on Layout 9, folding "switch to this layout" and "already
  // here - cycle its own mode forward" into the one menu row/command.
  // "Previous..." has no layout-select action to piggyback backward on
  // the same way, so it stays keyboard/script-only with no menu row at
  // all, same as "Next/Previous Graph Index"/"Next/Previous Plot
  // Layout" above.
  putAction("Next Sonification Visualization Mode", () -> {
    STUDY.sonificationMode = (STUDY.sonificationMode + 1) % SONIFICATION_MODE_COUNT;
    requestStudyRedraw();
  });

  putAction("Previous Sonification Visualization Mode", () -> {
    STUDY.sonificationMode = (STUDY.sonificationMode - 1 + SONIFICATION_MODE_COUNT) % SONIFICATION_MODE_COUNT;
    requestStudyRedraw();
  });

  // Cycles STUDY.sonificationMelodyShape (viewport2D.pde) between
  // sonification.pde's own SONIFICATION_MELODY_SHAPE_MIRROR (the
  // default) and _ASCENT - an independent toggle from sonificationMode
  // above, not a third/fourth/fifth mode, since it's the exact same
  // mode/lanes/pitch-option/voice-count either way, just a different
  // order to sweep those same lanes in (sonification.pde's own comment
  // on SONIFICATION_MELODY_SHAPE_MIRROR explains why this wasn't folded
  // into the mode enum the way Chord3/Chord5 were). Unlike "Next/
  // Previous Sonification Visualization Mode" above, there's no spare
  // Ctrl+Arrow slot left on Layout 9 to repurpose for this one (Up/Down
  // already does something meaningful there - cycling LAYER, which
  // changes what's actually being sonified - so, unlike Left/Right's own
  // otherwise-redundant impactGraphIndex, it can't be borrowed), so this
  // gets its own menu row instead (uiMenuBar.pde) - the one exception to
  // "a Next/Previous Sonification * pair never gets a menu row" that
  // pair's own comment above describes, precisely because this pair has
  // no keyboard route at all otherwise. Only one of the two is given a
  // menu row (same "forward only" choice as that comment's own
  // reasoning), "Previous..." stays named/scriptable but keyboard-and-
  // menu-free - with exactly 2 shapes, both directions do the same
  // single toggle anyway, so there's nothing a dedicated "Previous" menu
  // row would let someone reach that clicking "Next" twice doesn't
  // already reach just as fast.
  putAction("Next Sonification Melody Shape", () -> {
    STUDY.sonificationMelodyShape = (STUDY.sonificationMelodyShape + 1) % SONIFICATION_MELODY_SHAPE_COUNT;
    requestStudyRedraw();
  });

  putAction("Previous Sonification Melody Shape", () -> {
    STUDY.sonificationMelodyShape = (STUDY.sonificationMelodyShape - 1 + SONIFICATION_MELODY_SHAPE_COUNT) % SONIFICATION_MELODY_SHAPE_COUNT;
    requestStudyRedraw();
  });

  // Unconditionally sets STUDY.sonificationMelodyShape back to
  // SONIFICATION_MELODY_SHAPE_MIRROR, rather than toggling - used only by
  // "Export Sonification > Well-Tempered Variations" below, right before
  // switching to each new mode in its own queued sequence, so that
  // sequence never has to track or assume which shape a PREVIOUS mode's
  // own export run happened to leave selected (including one left over
  // from a person's earlier manual browsing with "Next Sonification
  // Melody Shape" above, not just this same export run). No menu row of
  // its own, same as "Export Sonification Finish Mode Step" below -
  // purely an internal step of that one queued sequence, not something a
  // person would run on its own.
  putAction("Reset Sonification Melody Shape", () -> {
    STUDY.sonificationMelodyShape = SONIFICATION_MELODY_SHAPE_MIRROR;
    requestStudyRedraw();
  });

  putAction("Increase Probability Height Step", () -> {
    if (STUDY.probabilityHeightInterval < 32) STUDY.probabilityHeightInterval *= 2.0;
    requestStudyRedraw();
  });

  putAction("Decrease Probability Height Step", () -> {
    if (STUDY.probabilityHeightInterval > 2) STUDY.probabilityHeightInterval *= 0.5;
    requestStudyRedraw();
  });

  putAction("Decrease Sum Interval", () -> {
    STUDY.decreaseSumInterval();
    requestStudyRedraw();
  });

  putAction("Increase Sum Interval", () -> {
    STUDY.increaseSumInterval();
    requestStudyRedraw();
  });

  putAction("Map Zoom Out", () -> {
    WORLD.zoom = (WORLD.zoom - 1 + 10) % 10;
    WORLD.VIEW_id = WORLD.FindGoodViewport((float) locationLongitude, (float) locationLatitude);
    requestWorldRedraw();
  });

  putAction("Map Zoom In", () -> {
    WORLD.zoom = (WORLD.zoom + 1) % 10;
    WORLD.VIEW_id = WORLD.FindGoodViewport((float) locationLongitude, (float) locationLatitude);
    requestWorldRedraw();
  });

  putAction("Camera View", () -> {
    if (Select3D.cameraSelection.length > 0) {
      WIN3D.currentCameraIndex = Select3D.cameraSelection[Select3D.cameraSelection.length - 1];
      WIN3D.apply_currentCameraIndex();
      modify_Viewport_Title();

      view_changed();

      UI_toolBar.revise();
    }
  });

  putAction("Face >> Section", () -> {
    convertSelectedFacesToSections();

    view_changed();
  });

  putAction("TerrainMesh >> Group", () -> {
    beginScene3DChange();

    Terrain.draw(TypeWindow.TerrainMesh);

    endScene3DChange();
  });

  putAction("TerrainGap >> Group", () -> {
    beginScene3DChange();

    Terrain.draw(TypeWindow.LandGap);

    endScene3DChange();
  });

  putAction("Change Seed/Material", () -> {
    UI_setTo_Modify_Seed(0);
  });

  putAction("Pick Seed/Material", () -> {
    UI_setTo_Modify_Seed(1);
  });

  putAction("Assign Seed/Material", () -> {
    UI_setTo_Modify_Seed(2);
  });

  putAction("Change tessellation", () -> {
    UI_setTo_Modify_Tessellation(0);
  });

  putAction("Pick tessellation", () -> {
    UI_setTo_Modify_Tessellation(1);
  });

  putAction("Assign tessellation", () -> {
    UI_setTo_Modify_Tessellation(2);
  });

  putAction("Change Layer", () -> {
    UI_setTo_Modify_Layer(0);
  });

  putAction("Pick Layer", () -> {
    UI_setTo_Modify_Layer(1);
  });

  putAction("Assign Layer", () -> {
    UI_setTo_Modify_Layer(2);
  });

  putAction("Change Visibility", () -> {
    UI_setTo_Modify_Visibility(0);
  });

  putAction("Pick Visibility", () -> {
    UI_setTo_Modify_Visibility(1);
  });

  putAction("Assign Visibility", () -> {
    UI_setTo_Modify_Visibility(2);
  });

  putAction("Change Weight", () -> {
    UI_setTo_Modify_Weight(0);
  });

  putAction("Pick Weight", () -> {
    UI_setTo_Modify_Weight(1);
  });

  putAction("Assign Weight", () -> {
    UI_setTo_Modify_Weight(2);
  });

  putAction("Flip Normal", () -> {
    UI_setTo_Modify_Normal(1);
  });

  putAction("Set-Out Normal", () -> {
    UI_setTo_Modify_Normal(2);
  });

  putAction("Set-In Normal", () -> {
    UI_setTo_Modify_Normal(3);
  });

  putAction("Get FirstVertex", () -> {
    UI_setTo_Modify_FirstVertex(1);
  });

  putAction("Change DegreeMax", () -> {
    UI_setTo_Modify_DegreeMax(0);
  });

  putAction("Pick DegreeMax", () -> {
    UI_setTo_Modify_DegreeMax(1);
  });

  putAction("Assign DegreeMax", () -> {
    UI_setTo_Modify_DegreeMax(2);
  });

  putAction("Change BranchTilt", () -> {
    UI_setTo_Modify_BranchTilt(0);
  });

  putAction("Pick BranchTilt", () -> {
    UI_setTo_Modify_BranchTilt(1);
  });

  putAction("Assign BranchTilt", () -> {
    UI_setTo_Modify_BranchTilt(2);
  });

  putAction("Change BranchTwist", () -> {
    UI_setTo_Modify_BranchTwist(0);
  });

  putAction("Pick BranchTwist", () -> {
    UI_setTo_Modify_BranchTwist(1);
  });

  putAction("Assign BranchTwist", () -> {
    UI_setTo_Modify_BranchTwist(2);
  });

  putAction("Change BranchRatio", () -> {
    UI_setTo_Modify_BranchRatio(0);
  });

  putAction("Pick BranchRatio", () -> {
    UI_setTo_Modify_BranchRatio(1);
  });

  putAction("Assign BranchRatio", () -> {
    UI_setTo_Modify_BranchRatio(2);
  });

  putAction("Change TreeBase", () -> {
    UI_setTo_Modify_TreeBase(0);
  });

  putAction("Pick TreeBase", () -> {
    UI_setTo_Modify_TreeBase(1);
  });

  putAction("Assign TreeBase", () -> {
    UI_setTo_Modify_TreeBase(2);
  });

  putAction("Change TrunkSize", () -> {
    UI_setTo_Modify_TrunkSize(0);
  });

  putAction("Pick TrunkSize", () -> {
    UI_setTo_Modify_TrunkSize(1);
  });

  putAction("Assign TrunkSize", () -> {
    UI_setTo_Modify_TrunkSize(2);
  });

  putAction("Change LeafSize", () -> {
    UI_setTo_Modify_LeafSize(0);
  });

  putAction("Pick LeafSize", () -> {
    UI_setTo_Modify_LeafSize(1);
  });

  putAction("Assign LeafSize", () -> {
    UI_setTo_Modify_LeafSize(2);
  });

  putAction("Model1DsProps", () -> {
    UI_setTo_Modify_Model1DsProps(0);
  });

  putAction("Pick Model1DsProps", () -> {
    UI_setTo_Modify_Model1DsProps(1);
  });

  putAction("Assign Model1DsProps", () -> {
    UI_setTo_Modify_Model1DsProps(2);
  });

  putAction("Orthographic", () -> {
    UI_setTo_View_ProjectionType(0);
  });

  putAction("Perspective", () -> {
    UI_setTo_View_ProjectionType(1);
  });

  putAction("Invert Selection", () -> {
    Select3D.invertSelection();
  });

  putAction("Deselect All", () -> {
    Select3D.deselectAll();
  });

  putAction("Select All", () -> {
    Select3D.selectAll();
  });

  putAction("Select All Cameras", () -> selectAllOfCategory(ObjectCategory.CAMERA));

  putAction("Select All Sections", () -> selectAllOfCategory(ObjectCategory.SECTION));

  putAction("Select All Solids", () -> selectAllOfCategory(ObjectCategory.SOLID));

  putAction("Select All Faces", () -> selectAllOfCategory(ObjectCategory.FACE));

  putAction("Select All Polylines", () -> selectAllOfCategory(ObjectCategory.POLYLINE));

  putAction("Select All Vertices", () -> selectAllOfCategory(ObjectCategory.VERTEX));
  putAction("Select All Terrain Vertices", () -> selectAllOfCategory(ObjectCategory.TERRAIN));

  putAction("Select All Groups", () -> selectAllOfCategory(ObjectCategory.GROUP));

  putAction("Select All Model1Ds", () -> selectAllOfCategory(ObjectCategory.MODEL1D));

  putAction("Select All Model2Ds", () -> selectAllOfCategory(ObjectCategory.MODEL2D));

  putAction("Select Solid", () -> switch_category(ObjectCategory.SOLID));

  putAction("Select Section", () -> switch_category(ObjectCategory.SECTION));

  putAction("Select Camera", () -> switch_category(ObjectCategory.CAMERA));

  putAction("Select TerrainVertex", () -> switch_category(ObjectCategory.TERRAIN));

  putAction("Select Model1Ds", () -> switch_category(ObjectCategory.MODEL1D));

  putAction("Select Model2Ds", () -> switch_category(ObjectCategory.MODEL2D));

  putAction("Select Group", () -> switch_category(ObjectCategory.GROUP));

  putAction("Select Face", () -> switch_category(ObjectCategory.FACE));

  putAction("Select Polyline", () -> switch_category(ObjectCategory.POLYLINE));

  putAction("Select Vertex", () -> switch_category(ObjectCategory.VERTEX));

  putAction("Soft Selection", () -> {
    Select3D.convert_Vertex_to_softSelection();

    switch_category(ObjectCategory.SOFTVERTEX);
  });

  putAction("Vertices >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Vertices_to_Groups(), ObjectCategory.GROUP));

  putAction("Faces >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Faces_to_Groups(), ObjectCategory.GROUP));

  putAction("Groups >> Faces", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Faces(), ObjectCategory.FACE));

  putAction("Polylines >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Polylines_to_Groups(), ObjectCategory.GROUP));

  putAction("Groups >> Polylines", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Polylines(), ObjectCategory.POLYLINE));

  putAction("Polylines >> Vertices", () -> convertAndSwitch(() -> Select3D.convert_Polylines_to_Vertices(), ObjectCategory.VERTEX));

  putAction("Vertices >> Polylines", () -> convertAndSwitch(() -> Select3D.convert_Vertices_to_Polylines(), ObjectCategory.POLYLINE));

  putAction("Groups >> Vertices", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX));

  putAction("Faces >> Vertices", () -> convertAndSwitch(() -> Select3D.convert_Faces_to_Vertices(), ObjectCategory.VERTEX));

  putAction("Vertices >> Faces", () -> convertAndSwitch(() -> Select3D.convert_Vertices_to_Faces(), ObjectCategory.FACE));

  putAction("Solids >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Solids_to_Groups(), ObjectCategory.GROUP));

  putAction("Groups >> Solids", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Solids(), ObjectCategory.SOLID));

  putAction("Model2Ds >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Model2Ds_to_Groups(), ObjectCategory.GROUP));

  putAction("Groups >> Model2Ds", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Model2Ds(), ObjectCategory.MODEL2D));

  putAction("Model1Ds >> Groups", () -> convertAndSwitch(() -> Select3D.convert_Model1Ds_to_Groups(), ObjectCategory.GROUP));

  putAction("Groups >> Model1Ds", () -> convertAndSwitch(() -> Select3D.convert_Groups_to_Model1Ds(), ObjectCategory.MODEL1D));

  putAction("Pick Select", () -> {
    UI_setTo_View_PickSelect(0);
  });

  putAction("Pick Select+", () -> {
    UI_setTo_View_PickSelect(1);
  });

  putAction("Pick Select-", () -> {
    UI_setTo_View_PickSelect(2);
  });

  putAction("Window Select", () -> {
    UI_setTo_View_WindowSelect(0);
  });

  putAction("Window Select+", () -> {
    UI_setTo_View_WindowSelect(1);
  });

  putAction("Window Select-", () -> {
    UI_setTo_View_WindowSelect(2);
  });

  putAction("Select Near Selected Vertices", () -> {
    Select3D.selectNearVertices();
  });

  putAction("Weld Objects Selected Vertices", () -> {
    Modify3D.weldObjectsVertices_Selection(User3D.modifierWeldThreshold);
  });

  putAction("Weld Scene Selected Vertices", () -> {
    Modify3D.weldSceneVertices_Selection(User3D.modifierWeldThreshold);
  });

  putAction("Reposition Selected Vertices", () -> {
    Modify3D.repositionVertices_Selection();
  });

  putAction("Separate Selected Vertices", () -> {
    Modify3D.separateVertices_Selection();
  });

  putAction("Select Scene Isolated Vertices", () -> {
    Select3D.isolatedVertices_Scene();
  });

  putAction("Delete Scene Isolated Vertices", () -> {
    Delete3D.isolatedVertices_Scene();
  });

  putAction("Delete Selection Isolated Vertices", () -> {
    Delete3D.isolatedVertices_Selection();
  });

  putAction("Delete Scene Empty Groups", () -> {
    allGroups.deleteEmptyGroups_Scene();
  });

  putAction("Delete Selection", () -> {
    Delete3D.selection();
  });

  // "Strip" rather than "Delete"/"Clear" - this never deletes an
  // entity, only blanks its own extraParams metadata back to "" (its
  // documented default, extraParamsHelpers.pde) - and, unlike "Clear",
  // doesn't suggest the metadata being removed was itself bad/unwanted,
  // just that it's being taken off these entities. The real work is
  // stripExtraParams_Selection()/stripExtraParams_Scene()
  // (extraParamsSelection.pde, undo-wrapped there) - these two lambdas
  // are thin wrappers around them, same as every other action here
  // wraps a real method elsewhere (Delete3D.selection(),
  // allGroups.deleteEmptyGroups_Scene(), ...) rather than putting its
  // own logic directly in the lambda.
  putAction("Strip ExtraParams Selection", () -> {
    stripExtraParams_Selection();
  });

  putAction("Strip ExtraParams Scene", () -> {
    stripExtraParams_Scene();
  });

  putAction("Dettach from Groups Selection", () -> {
    allGroups.dettachFromGroups_Selection();
  });

  putAction("Ungroup Selection", () -> {
    allGroups.ungroup_Selection();
  });

  putAction("Group Selection", () -> {
    allGroups.group_Selection(1);
  });

  putAction("Attach Selection to Last Group", () -> {
    allGroups.group_Selection(0);
  });

  putAction("Clone Selection (Identical)", () -> {
    Clone3D.selection(true);
  });

  putAction("Clone Selection (Variation)", () -> {
    Clone3D.selection(false);
  });

  putAction("Auto-Normal Selected Faces", () -> {
    Modify3D.autoNormalFaces_Selection();
  });

  putAction("Auto Phase Ratio Selected Faces", () -> {
    Modify3D.autoPhaseRatioFaces_Selection();
  });

  putAction("Force Triangulate Selected Faces", () -> {
    Modify3D.forceTriangulateFaces_Selection();
  });

  putAction("Corrugate Selected Faces", () -> {
    Modify3D.corrugateFaces_Selection();
  });

  putAction("Insert Corner Openings", () -> {
    Modify3D.insertCornerOpenings_Selection();
  });

  putAction("Insert Parallel Openings", () -> {
    Modify3D.insertParallelOpenings_Selection();
  });

  putAction("Insert Rotated Openings", () -> {
    Modify3D.insertRotatedOpenings_Selection();
  });

  putAction("Insert Edge Openings", () -> {
    Modify3D.insertEdgeOpenings_Selection();
  });

  putAction("Inset Faces", () -> {
    Modify3D.insetFaces_Selection();
  });

  putAction("Passive Solar Inset", () -> {
    Modify3D.passiveSolarInsetFaces_Selection();
  });

  putAction("Optimize Faces", () -> {
    Modify3D.optimizeFace_Selection();
  });

  putAction("Grid Tessellate", () -> {
    Modify3D.tessellateRowsColumns_Selection();
  });

  putAction("Quad Tessellate", () -> {
    Modify3D.tessellateRectangular_Selection();
  });

  putAction("Triangle Tessellate", () -> {
    Modify3D.tessellateTriangular_Selection();
  });

  putAction("Square Tiling", () -> {
    Modify3D.tilingSquare_Selection();
  });

  putAction("Hexagon Tiling", () -> {
    Modify3D.tilingHexagon_Selection();
  });

  putAction("Cairo Tiling", () -> {
    Modify3D.tilingCairo_Selection();
  });

  putAction("Equilateral Tiling", () -> {
    Modify3D.tilingEquilateral_Selection();
  });

  putAction("Rhombille Tiling", () -> {
    Modify3D.tilingRhombille_Selection();
  });

  putAction("Rhombitrihexagon Tiling", () -> {
    Modify3D.tilingRhombitrihexagon_Selection();
  });

  putAction("Truncated Hexagon Tiling", () -> {
    Modify3D.tilingTruncatedHexagon_Selection();
  });

  putAction("Trihexagon Tiling", () -> {
    Modify3D.tilingTrihexagon_Selection();
  });

  putAction("Truncated Square Tiling", () -> {
    Modify3D.tilingTruncatedSquare_Selection();
  });

  putAction("Truncated Trihexagon Tiling", () -> {
    Modify3D.tilingTruncatedTrihexagon_Selection();
  });

  putAction("Snub Square Tiling", () -> {
    Modify3D.tilingSnubSquare_Selection();
  });

  putAction("Extrude Face Edges", () -> {
    Modify3D.extrudeFaceEdges_Selection();
  });

  putAction("Thicken Selected Faces", () -> {
    Modify3D.thickenFaces_Selection();
  });

  putAction("Merge Coplanar Faces", () -> {
    Modify3D.mergeCoplanarFaces_Selection();
  });

  putAction("Cap Holes", () -> {
    Modify3D.capHoles_Selection();
  });

  putAction("Offset(above) Vertices", () -> {
    Modify3D.offsetVertices_Selection(0, abs(User3D.modifierOffsetAmount));
  });

  putAction("Offset(below) Vertices", () -> {
    Modify3D.offsetVertices_Selection(0, -abs(User3D.modifierOffsetAmount));
  });

  putAction("Offset(expand) Vertices", () -> {
    Modify3D.offsetVertices_Selection(1, abs(User3D.modifierOffsetAmount));
  });

  putAction("Offset(shrink) Vertices", () -> {
    Modify3D.offsetVertices_Selection(1, -abs(User3D.modifierOffsetAmount));
  });

  putAction("Reverse Visibility of All Faces", () -> {
    Modify3D.reverseVisibilityFaces_Scene();
  });

  putAction("Hide All Faces", () -> {
    Modify3D.changeVisibilityFaces_Scene(0);
  });

  putAction("Unhide All Faces", () -> {
    Modify3D.changeVisibilityFaces_Scene(1);
  });

  putAction("Hide Selected Faces", () -> {
    Modify3D.changeVisibilityFaces_Selection(0);
  });

  putAction("Unhide Selected Faces", () -> {
    Modify3D.changeVisibilityFaces_Selection(1);
  });

  // The Faces quintet's own exact polyline counterpart - Modify3D already
  // had changeVisibilityPolylines_Selection()/changeVisibilityPolylines_Scene()/
  // reverseVisibilityPolylines_Scene() fully implemented (isolate_Selection()
  // itself already calls two of them), but none of the 5 were ever wired to
  // a putAction - the Modify menu's "Reverse Visibility of All Polylines"/
  // "Hide All Polylines"/"Unhide Selected Polylines"/"Unhide All Polylines"
  // menu items were dead clicks (allActions.get() returned null), and
  // "Hide Selected Polylines" silently ran the WRONG handler - see
  // "Show/Hide Selected Polylines Vertices"'s own comment above for why.
  putAction("Reverse Visibility of All Polylines", () -> {
    Modify3D.reverseVisibilityPolylines_Scene();
  });

  putAction("Hide All Polylines", () -> {
    Modify3D.changeVisibilityPolylines_Scene(0);
  });

  putAction("Unhide All Polylines", () -> {
    Modify3D.changeVisibilityPolylines_Scene(1);
  });

  putAction("Hide Selected Polylines", () -> {
    Modify3D.changeVisibilityPolylines_Selection(0);
  });

  putAction("Unhide Selected Polylines", () -> {
    Modify3D.changeVisibilityPolylines_Selection(1);
  });

  putAction("Isolate Selection", () -> {
    Modify3D.isolate_Selection();
  });

  putAction("Flatten Selected Terrain Vertices", () -> {
    Modify3D.flattenTerrainVertices();
  });

  putAction("Relax Selected Vertices", () -> {
    Modify3D.relaxVertices_Selection();
  });

  putAction("Skew Selected Vertices", () -> {
    Modify3D.skewVertices_Selection();
  });

  putAction("Twist Selected Vertices", () -> {
    Modify3D.twistVertices_Selection();
  });

  putAction("Bend Selected Vertices", () -> {
    Modify3D.bendVertices_Selection();
  });

  // Relax/Skew/Twist/Bend all read their pivot/extents from
  // Select3D.vertexSelection (see modify3D.pde), so running one of them
  // directly against a GROUP-category selection is a silent no-op -
  // there's nothing in vertexSelection to act on. These four wrap the
  // existing "Groups >> Vertices" conversion (actions.pde, above) around
  // the matching vertex modifier, so a group selected at the group level
  // can be relaxed/skewed/twisted/bent in one step, without first
  // switching to vertex selection by hand. Selection ends up at VERTEX
  // category afterward, same as "Groups >> Vertices" on its own would
  // leave it.
  putAction("Relax Selected Group", () -> {
    convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX);
    Modify3D.relaxVertices_Selection();
  });

  putAction("Skew Selected Group", () -> {
    convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX);
    Modify3D.skewVertices_Selection();
  });

  putAction("Twist Selected Group", () -> {
    convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX);
    Modify3D.twistVertices_Selection();
  });

  putAction("Bend Selected Group", () -> {
    convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX);
    Modify3D.bendVertices_Selection();
  });

  putAction("Passive Solar Touch Selected Vertices", () -> {
    Modify3D.passiveSolarTouchVertices_Selection();
  });

  putAction("Passive Solar Touch Selected Group", () -> {
    convertAndSwitch(() -> Select3D.convert_Groups_to_Vertices(), ObjectCategory.VERTEX);
    Modify3D.passiveSolarTouchVertices_Selection();
  });

  putAction("Add People on Land", () -> {
    Create3D.add_onTerrain(1); // 1 = people
  });

  putAction("Add 2D-Trees on Land", () -> {
    Create3D.add_onTerrain(2); // 2 = 2D trees
  });

  putAction("Add 1D-Trees on Land", () -> {
    Create3D.add_onTerrain(3); // 3 = 1D trees
  });

  putAction("Delete All Model1Ds", () -> {
    allModel1Ds.makeEmpty(0);
  });

  putAction("Delete All Model2Ds", () -> {
    allModel2Ds.makeEmpty(0);
  });

  putAction("Delete All Groups", () -> {
    allGroups.makeEmpty(0);
  });

  putAction("Delete All Solids", () -> {
    allSolids.makeEmpty(0);
  });

  putAction("Delete All Sections", () -> {
    allSections.makeEmpty(0);
  });

  putAction("Delete All Cameras", () -> {
    allCameras.makeEmpty(0);
  });

  putAction("Delete All Faces", () -> {
    allFaces.makeEmpty(0);
  });

  putAction("Delete All Polylines", () -> {
    allPolylines.makeEmpty(0);
  });

  putAction("Delete All", () -> {
    deleteAll();
  });

  putAction("TargetRoll", () -> {
    UI_setTo_View_TargetRoll(0);
  });

  putAction("TargetRollZ", () -> {
    UI_setTo_View_TargetRoll(1);
  });

  putAction("TargetRollXY", () -> {
    UI_setTo_View_TargetRoll(2);
  });

  putAction("CameraRoll", () -> {
    UI_setTo_View_CameraRoll(0);
  });

  putAction("CameraRollZ", () -> {
    UI_setTo_View_CameraRoll(1);
  });

  putAction("CameraRollXY", () -> {
    UI_setTo_View_CameraRoll(2);
  });

  putAction("Orbit", () -> {
    UI_setTo_View_Orbit(0);
  });

  putAction("OrbitZ", () -> {
    UI_setTo_View_Orbit(1);
  });

  putAction("OrbitXY", () -> {
    UI_setTo_View_Orbit(2);
  });

  putAction("TerrainOrbit", () -> {
    UI_setTo_View_TerrainOrbit(0);
  });

  putAction("Pan", () -> {
    UI_setTo_View_Pan(0);
  });

  putAction("PanX", () -> {
    UI_setTo_View_Pan(1);
  });

  putAction("PanY", () -> {
    UI_setTo_View_Pan(2);
  });

  putAction("Zoom", () -> {
    UI_setTo_View_ZOOM(0);
  });

  putAction("Default Zoom", () -> {
    UI_setTo_View_ZOOM(1);
  });

  putAction("TruckX", () -> {
    UI_setTo_View_Truck(1);
  });

  putAction("TruckY", () -> {
    UI_setTo_View_Truck(2);
  });

  putAction("TruckZ", () -> {
    UI_setTo_View_Truck(0);
  });

  putAction("DistZ", () -> {
    UI_setTo_View_Truck(0);
  });

  putAction("CameraDistance", () -> {
    UI_setTo_View_CameraDistance(0);
  });

  putAction("DistMouseXY", () -> {
    UI_setTo_View_DistMouseXY(0);
  });

  putAction("Look at Origin", () -> {
    UI_setTo_View_LookAtOrigin(0);
  });

  putAction("Look at Cursor", () -> {
    UI_setTo_View_LookAtDirection(0);
  });

  putAction("Look at Selection", () -> {
    UI_setTo_View_LookAtSelection(0);
  });

  putAction("3DModelSize", () -> {
    UI_setTo_View_3DModelSize();
  });

  putAction("SkydomeSize", () -> {
    UI_setTo_View_SkydomeSize();
  });

  putAction("AllModelSize", () -> {
    UI_setTo_View_AllModelSize();
  });

  putAction("Display All Viewports", () -> {
    UI_setTo_Viewport(0);
  });

  putAction("Enlarge 3D Viewport", () -> {
    UI_setTo_Viewport(1);
  });

  putAction("Enlarge Time Viewport", () -> {
    UI_setTo_Viewport(2);
  });

  putAction("Enlarge Map Viewport", () -> {
    UI_setTo_Viewport(3);
  });

  putAction("Top", () -> {
    UI_setTo_View_3DViewPoint(0);
  });

  putAction("Front", () -> {
    UI_setTo_View_3DViewPoint(1);
  });

  putAction("Left", () -> {
    UI_setTo_View_3DViewPoint(2);
  });

  putAction("Back", () -> {
    UI_setTo_View_3DViewPoint(3);
  });

  putAction("Right", () -> {
    UI_setTo_View_3DViewPoint(4);
  });

  putAction("Bottom", () -> {
    UI_setTo_View_3DViewPoint(5);
  });

  putAction("S.W.", () -> {
    UI_setTo_View_3DViewPoint(6);
  });

  putAction("S.E.", () -> {
    UI_setTo_View_3DViewPoint(7);
  });

  putAction("N.E.", () -> {
    UI_setTo_View_3DViewPoint(8);
  });

  putAction("N.W.", () -> {
    UI_setTo_View_3DViewPoint(9);
  });

  putAction("PivotX:Minimum", () -> {
    UI_setTo_View_PivotX(-1);
  });

  putAction("PivotX:Center", () -> {
    UI_setTo_View_PivotX(0);
  });

  putAction("PivotX:Maximum", () -> {
    UI_setTo_View_PivotX(1);
  });

  putAction("PivotY:Minimum", () -> {
    UI_setTo_View_PivotY(-1);
  });

  putAction("PivotY:Center", () -> {
    UI_setTo_View_PivotY(0);
  });

  putAction("PivotY:Maximum", () -> {
    UI_setTo_View_PivotY(1);
  });

  putAction("PivotZ:Minimum", () -> {
    UI_setTo_View_PivotZ(-1);
  });

  putAction("PivotZ:Center", () -> {
    UI_setTo_View_PivotZ(0);
  });

  putAction("PivotZ:Maximum", () -> {
    UI_setTo_View_PivotZ(1);
  });

  putAction("Show Ensemble Observation stations",   () -> {WORLD.ensembleObservationDisplayAll = 1; WORLD.revise();});
  putAction("Show Ensemble Observation nearest",    () -> {WORLD.ensembleObservationDisplayNear = true; WORLD.revise();});
  putAction("Show NAEFS Forecast stations",  () -> {WORLD.naefsForecastDisplayAll = 1; WORLD.revise();});
  putAction("Show NAEFS Forecast nearest",   () -> {WORLD.naefsForecastDisplayNear = true; WORLD.revise();});
  putAction("Show Climate Engineering stations", () -> {WORLD.climateEngineeringDisplayAll = 1; WORLD.revise();});
  putAction("Show Climate Engineering nearest",  () -> {WORLD.climateEngineeringDisplayNear = true; WORLD.revise();});
  putAction("Show Climate Archive stations", () -> {WORLD.climateArchiveDisplayAll = 1; WORLD.revise();});
  putAction("Show Climate Archive nearest",  () -> {WORLD.climateArchiveDisplayNear = true; WORLD.revise();});
  putAction("Show Climate Typical Year stations", () -> {WORLD.climateTypicalYearDisplayAll = 1; WORLD.revise();});
  putAction("Show Climate Typical Year nearest",  () -> {WORLD.climateTypicalYearDisplayNear = true; WORLD.revise();});

  putAction("Hide Ensemble Observation stations",   () -> {WORLD.ensembleObservationDisplayAll = 0; WORLD.revise();});
  putAction("Hide Ensemble Observation nearest",    () -> {WORLD.ensembleObservationDisplayNear = false; WORLD.revise();});
  putAction("Hide NAEFS Forecast stations",  () -> {WORLD.naefsForecastDisplayAll = 0; WORLD.revise();});
  putAction("Hide NAEFS Forecast nearest",   () -> {WORLD.naefsForecastDisplayNear = false; WORLD.revise();});
  putAction("Hide Climate Engineering stations", () -> {WORLD.climateEngineeringDisplayAll = 0; WORLD.revise();});
  putAction("Hide Climate Engineering nearest",  () -> {WORLD.climateEngineeringDisplayNear = false; WORLD.revise();});
  putAction("Hide Climate Archive stations", () -> {WORLD.climateArchiveDisplayAll = 0; WORLD.revise();});
  putAction("Hide Climate Archive nearest",  () -> {WORLD.climateArchiveDisplayNear = false; WORLD.revise();});
  putAction("Hide Climate Typical Year stations", () -> {WORLD.climateTypicalYearDisplayAll = 0; WORLD.revise();});
  putAction("Hide Climate Typical Year nearest",  () -> {WORLD.climateTypicalYearDisplayNear = false; WORLD.revise();});

  putAction("Show Terrain Mesh",     () -> {Terrain.displaySurface = true; view_changed();});
  putAction("Show Terrain Texture",  () -> {Terrain.displayTexture = true; view_changed();});
  putAction("Show Terrain Vertices",   () -> {Terrain.displayPoints = true; view_changed();});
  putAction("Show Terrain Depth",    () -> {Terrain.displayDepth = true; view_changed();});
  putAction("Show Vertices",      () -> {allPoints.displayAll = true; view_changed();});
  putAction("Show Edges",         () -> {allFaces.displayEdges = true; view_changed();});
  putAction("Show Normals",       () -> {allFaces.showNormalLines = true; view_changed();});
  putAction("Show Leaves",        () -> {allModel1Ds.displayLeaves = true; view_changed();});
  putAction("Show Model1Ds",      () -> {allModel1Ds.displayAll = true; view_changed();});
  putAction("Show Model2Ds",      () -> {allModel2Ds.displayAll = true; view_changed();});
  putAction("Show Polylines",     () -> {allPolylines.displayAll = true; view_changed();});
  putAction("Show Faces",         () -> {allFaces.displayAll = true; view_changed();});
  putAction("Show Solids",        () -> {allSolids.displayAll = true; view_changed();});
  putAction("Show Sections",      () -> {allSections.displayAll = true; view_changed();});
  putAction("Show Cameras",       () -> {allCameras.displayAll = true; view_changed();});
  putAction("Show Sky",           () -> {Sky3D.displaySurface = true; view_changed();});
  putAction("Show Sun Grid",      () -> {Sun3D.displayGrid = true; view_changed();});
  putAction("Show Sun Path",      () -> {Sun3D.displayPath = true; view_changed();});
  putAction("Show Sun Pattern",   () -> {Sun3D.displayPattern = true; view_changed();});
  putAction("Show Sun Surface",   () -> {Sun3D.displaySurface = true; view_changed();});
  putAction("Show Moon Surface",  () -> {Moon3D.displaySurface = true; view_changed();});
  putAction("Show Planets",       () -> {AllPlanets3D.display = true; view_changed();});
  putAction("Show Earth Surface", () -> {Earth3D.displaySurface = true; view_changed();});
  putAction("Show Troposphere",   () -> {Tropo3D.displaySurface = true; view_changed();});
  putAction("Show Solar Section", () -> {allSolarImpacts.displayImage = true; view_changed();});
  putAction("Show Solid Section", () -> {allSolidImpacts.displayImage = true; view_changed();});
  putAction("Show Wind Flow",     () -> {allWindFlows.displayAll = true; view_changed();});

  putAction("Hide Terrain Mesh",     () -> {Terrain.displaySurface = false; view_changed();});
  putAction("Hide Terrain Texture",  () -> {Terrain.displayTexture = false; view_changed();});
  putAction("Hide Terrain Vertices",   () -> {Terrain.displayPoints = false; view_changed();});
  putAction("Hide Terrain Depth",    () -> {Terrain.displayDepth = false; view_changed();});
  putAction("Hide Vertices",      () -> {allPoints.displayAll = false; view_changed();});
  putAction("Hide Edges",         () -> {allFaces.displayEdges = false; view_changed();});
  putAction("Hide Normals",       () -> {allFaces.showNormalLines = false; view_changed();});
  putAction("Hide Leaves",        () -> {allModel1Ds.displayLeaves = false; view_changed();});
  putAction("Hide Model1Ds",      () -> {allModel1Ds.displayAll = false; view_changed();});
  putAction("Hide Model2Ds",      () -> {allModel2Ds.displayAll = false; view_changed();});
  putAction("Hide Polylines",     () -> {allPolylines.displayAll = false; view_changed();});
  putAction("Hide Faces",         () -> {allFaces.displayAll = false; view_changed();});
  putAction("Hide Solids",        () -> {allSolids.displayAll = false; view_changed();});
  putAction("Hide Sections",      () -> {allSections.displayAll = false; view_changed();});
  putAction("Hide Cameras",       () -> {allCameras.displayAll = false; view_changed();});
  putAction("Hide Sky",           () -> {Sky3D.displaySurface = false; view_changed();});
  putAction("Hide Sun Grid",      () -> {Sun3D.displayGrid = false; view_changed();});
  putAction("Hide Sun Path",      () -> {Sun3D.displayPath = false; view_changed();});
  putAction("Hide Sun Pattern",   () -> {Sun3D.displayPattern = false; view_changed();});
  putAction("Hide Sun Surface",   () -> {Sun3D.displaySurface = false; view_changed();});
  putAction("Hide Moon Surface",  () -> {Moon3D.displaySurface = false; view_changed();});
  putAction("Hide Planets",       () -> {AllPlanets3D.display = false; view_changed();});
  putAction("Hide Earth Surface", () -> {Earth3D.displaySurface = false; view_changed();});
  putAction("Hide Troposphere",   () -> {Tropo3D.displaySurface = false; view_changed();});
  putAction("Hide Solar Section", () -> {allSolarImpacts.displayImage = false; view_changed();});
  putAction("Hide Solid Section", () -> {allSolidImpacts.displayImage = false; view_changed();});
  putAction("Hide Wind Flow",     () -> {allWindFlows.displayAll = false; view_changed();});


  putAction("Show Selected Solids",                 () -> {Select3D.solidDisplayEdges = true; view_changed();});
  putAction("Show Selected Sections",               () -> {Select3D.sectionDisplayEdges = true; view_changed();});
  putAction("Show Selected Cameras",                () -> {Select3D.cameraDisplayFrustum = true; view_changed();});
  putAction("Show Selected Terrain Vertices",             () -> {Select3D.terrainDisplayVertices = true; view_changed();});
  putAction("Show Selected Faces Edges",            () -> {Select3D.faceDisplayEdges = true; view_changed();});
  putAction("Show Selected Polylines Vertices",     () -> {Select3D.polylineDisplayVertices = true; view_changed();});
  putAction("Show Selected Faces Vertex Count",     () -> {Select3D.faceDisplayVertexSelection = true; view_changed();});
  putAction("Show Selected Polylines Vertex Count", () -> {Select3D.polylineDisplayVertexSelection = true; view_changed();});
  putAction("Show Selected Vertices",               () -> {Select3D.vertexDisplayMarkers = true; view_changed();});
  putAction("Show Selected REF Pivot",              () -> {Select3D.pivotDisplayReference = true; view_changed();});
  putAction("Show Selected Group Pivot",            () -> {Select3D.groupDisplayPivot = true; view_changed();});
  putAction("Show Selected Group Edges",            () -> {Select3D.groupDisplayEdges = true; view_changed();});
  putAction("Show Selected Group Box",              () -> {Select3D.groupDisplayBox = true; view_changed();});
  putAction("Show Selected 2D Edges",               () -> {Select3D.model2DDisplayBounds = true; view_changed();});
  putAction("Show Selected 1D Edges",               () -> {Select3D.model1DDisplayBounds = true; view_changed();});
  putAction("Show Modifier Bounding Box",           () -> {Select3D.modifierDisplayBoundingBox = true; view_changed();});

  putAction("Hide Selected Solids",                 () -> {Select3D.solidDisplayEdges = false; view_changed();});
  putAction("Hide Selected Sections",               () -> {Select3D.sectionDisplayEdges = false; view_changed();});
  putAction("Hide Selected Cameras",                () -> {Select3D.cameraDisplayFrustum = false; view_changed();});
  putAction("Hide Selected Terrain Vertices",             () -> {Select3D.terrainDisplayVertices = false; view_changed();});
  putAction("Hide Selected Faces Edges",            () -> {Select3D.faceDisplayEdges = false; view_changed();});
  putAction("Hide Selected Polylines Vertices",     () -> {Select3D.polylineDisplayVertices = false; view_changed();});
  putAction("Hide Selected Faces Vertex Count",     () -> {Select3D.faceDisplayVertexSelection = false; view_changed();});
  putAction("Hide Selected Polylines Vertex Count", () -> {Select3D.polylineDisplayVertexSelection = false; view_changed();});
  putAction("Hide Selected Vertices",               () -> {Select3D.vertexDisplayMarkers = false; view_changed();});
  putAction("Hide Selected REF Pivot",              () -> {Select3D.pivotDisplayReference = false; view_changed();});
  putAction("Hide Selected Group Pivot",            () -> {Select3D.groupDisplayPivot = false; view_changed();});
  putAction("Hide Selected Group Edges",            () -> {Select3D.groupDisplayEdges = false; view_changed();});
  putAction("Hide Selected Group Box",              () -> {Select3D.groupDisplayBox = false; view_changed();});
  putAction("Hide Selected 2D Edges",               () -> {Select3D.model2DDisplayBounds = false; view_changed();});
  putAction("Hide Selected 1D Edges",               () -> {Select3D.model1DDisplayBounds = false; view_changed();});
  putAction("Hide Modifier Bounding Box",           () -> {Select3D.modifierDisplayBoundingBox = false; view_changed();});

  // The 11 numbered "Layout N" plot layouts (plotLayoutIndex -2..8,
  // viewport2D.pde's own setupPlot_N()/setupPlot_cycles()) were
  // previously registered by this same loop, concatenating "Layout " +
  // the index - a literal name nowhere in source, so invisible to
  // scripts/extract_command_names.py's putAction(...) pattern (the
  // "Layout " prefix was one of check_command_coverage.py's three
  // known, accepted "missing" artifacts). Given real, descriptive
  // names instead (matching what each layout actually plots - see each
  // setupPlot_N()'s own header comment), each is registered
  // individually here as its own literal putAction(...) call, same as
  // every other named menu action, so pattern 2 now finds all 11 with
  // no special-casing needed.
  putAction("Direct Solar Energy Along Sun-Path Cycles", () -> {
    STUDY.plotLayoutIndex = -2;
    STUDY.revise();
  });
  putAction("Direct Solar Effects Along Sun-Path Cycles", () -> {
    STUDY.plotLayoutIndex = -1;
    STUDY.revise();
  });
  putAction("Default Hourly and Daily Climate/Weather Plots", () -> {
    STUDY.plotLayoutIndex = 0;
    STUDY.revise();
  });
  putAction("Solar Energy-Based Hourly and Daily Climate/Weather Plots", () -> {
    STUDY.plotLayoutIndex = 1;
    STUDY.revise();
  });
  putAction("Solar Effects-Based Hourly and Daily Climate/Weather Plots", () -> {
    STUDY.plotLayoutIndex = 2;
    STUDY.revise();
  });
  putAction("Wind-Based Hourly and Daily Climate/Weather Plots", () -> {
    STUDY.plotLayoutIndex = 3;
    STUDY.revise();
  });
  putAction("Probabilistic Hourly and Daily Temperature Plots", () -> {
    STUDY.plotLayoutIndex = 4;
    STUDY.revise();
  });
  putAction("Scenario-Based Hourly Climate/Weather Temperature Patterns", () -> {
    STUDY.plotLayoutIndex = 5;
    STUDY.revise();
  });
  putAction("Scenario-Based Hourly Climate/Weather Wind Speed Patterns", () -> {
    STUDY.plotLayoutIndex = 6;
    STUDY.revise();
  });
  putAction("Various Hourly Climate/Weather Element Patterns", () -> {
    STUDY.plotLayoutIndex = 7;
    STUDY.revise();
  });
  putAction("Hourly and Daily Direct and Diffuse Solar Patterns", () -> {
    STUDY.plotLayoutIndex = 8;
    STUDY.revise();
  });
  // Unlike every other "Layout N" action above (a plain, unconditional
  // plotLayoutIndex switch), re-running this one while already on
  // Layout 9 delegates to "Next Sonification Visualization Mode" (see
  // that action's own comment above) instead of just re-switching to
  // the same layout (what a plain switch-only body would otherwise do
  // here - a visible no-op, same as clicking any other already-selected
  // layout). This doubles as both "switch to the piano roll" and
  // "already here, show me the next mode" in this one menu row/command,
  // without duplicating that action's own cycling logic (same
  // callAction()-delegation shape "Advance/Rewind Troposphere Time"
  // above already use for their own aliased actions).
  putAction("Sonification Piano-Roll and Hourly Climate/Weather Plots", () -> {
    if (STUDY.plotLayoutIndex == 9) {
      callAction("Next Sonification Visualization Mode");
    } else {
      STUDY.plotLayoutIndex = 9;
      STUDY.revise();
    }
  });

  // The 11 default 3D-model presets used to be registered via a loop
  // over "3D-model " + n, same pattern as the old "Layout " + n loop
  // above - each is now its own individual literal-string registration
  // with a name describing what Create3D.add_DefaultModel(n) actually
  // builds, so extract_command_names.py's pattern 2 (a literal name in
  // quotes) picks them up with no special-casing.
  putAction("Single Sphere Test Model", () -> {
    deleteAll();
    Create3D.add_DefaultModel(1);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("Simple Hip-Roof Box House", () -> {
    deleteAll();
    Create3D.add_DefaultModel(2);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("Tiered Box Building", () -> {
    deleteAll();
    Create3D.add_DefaultModel(3);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("House with Slopes on East and West Sides", () -> {
    deleteAll();
    Create3D.add_DefaultModel(4);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("House with Slopes on North and South Sides", () -> {
    deleteAll();
    Create3D.add_DefaultModel(5);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("House with Flanking Domes", () -> {
    deleteAll();
    Create3D.add_DefaultModel(6);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("Three Solid Domes of Varying Size", () -> {
    deleteAll();
    Create3D.add_DefaultModel(7);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("Parametric Surface Model", () -> {
    deleteAll();
    Create3D.add_DefaultModel(8);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("Polygon Hyperboloid Model", () -> {
    deleteAll();
    Create3D.add_DefaultModel(9);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("YC Book Building Complex", () -> {
    deleteAll();
    Create3D.add_DefaultModel(10);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });
  putAction("One Horizontal Section", () -> {
    deleteAll();
    Create3D.add_DefaultModel(11);
    allSolidImpacts.calculate_ImpactOnSections();
    UI_rollout.revise();
    WIN3D.revise();
  });

  UI_rollout.registerSpinnerActions();
  UI_rollout.registerReassignActions();

  // Opens the keyboard map overlay (uiKeyboardMap.pde) - same thing '?'
  // does (solarchvision_bim.pde's keyPressed()), reachable here too so
  // it's also callable from the "Guide" menu and the command line, same
  // as every other action.
  putAction("Show Keyboard Map", () -> UI_keyboardMap.show());

  // Opens the mouse guide overlay (uiMouseGuide.pde) - same thing
  // Ctrl+? does (solarchvision_bim.pde's keyPressed()), reachable here
  // too for the same reasons as "Show Keyboard Map" just above.
  putAction("Show Mouse Guide", () -> UI_mouseGuide.show());

  //allActions.keySet().stream().sorted().forEach(System.out::println);
}

void requestStudyRedraw () {
  STUDY.revise();
}

void requestWorldRedraw () {
  WORLD.revise();
}

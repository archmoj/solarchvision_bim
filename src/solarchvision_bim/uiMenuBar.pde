static final char DIVIDER_MARK = '—';
final String ___divider___ = String.valueOf(DIVIDER_MARK);

class UI_menuBar {

  final static String CLASS_STAMP = "uiMenuBar";

  // ---------------------------------------------------------------------
  // Layout / interaction state
  // ---------------------------------------------------------------------

  boolean update = true;

  int selected_parent = -1;
  int selected_child = 0;

  // Whether Alt is currently held down - kept in sync by
  // solarchvision_bim.pde's keyPressed()/keyReleased() (not by this
  // class itself, which has no KeyEvent of its own once Alt alone is
  // pressed/released with no other key). drawParentTab(), below, reads
  // this to highlight each tab's Alt+<letter> mnemonic while it's true.
  boolean altHeld = false;

  // ---------------------------------------------------------------------
  // Hover hint (optional one-line commands.json summary shown in the
  // console bar's own hint line while hovering an open dropdown's row -
  // see showMenuItemHint()/clearMenuItemHintIfShown() below)
  // ---------------------------------------------------------------------

  // True only while OUR hint - not some unrelated real command's own
  // directive line (runScript.pde's COMMAND_HEAD echo, or its own
  // no-args usage hint) - is the one currently drawn there, so leaving
  // hover/closing the dropdown only ever clears a hint we put up
  // ourselves, never clobbers a real command's line that happened to
  // already be showing when hover began.
  private boolean hintCurrentlyShown = false;

  // Called from drawChildRow() whenever the mouse is over that exact
  // row. Looks up label's own commands.json summary (lookupCommandSummary(),
  // updateFolders.pde) and shows it in the console bar's hint-colored
  // directive line (UI_consoleBar.drawDirective(txt, false) - the same
  // red "hint" bucket runScript.pde's own no-args usage hint uses, not
  // the blue "command ran" one), same as a plain drawDirective() call
  // elsewhere - no .revise() here: draw_UI_layers() always draws
  // UI_menuBar before UI_consoleBar within one frame, so calling
  // UI_consoleBar.revise() here would just have UI_consoleBar.draw()
  // immediately repaint over (erase) the hint this same frame.
  // Per the user's own call: silent (no fallback text) for the many
  // labels with no matching entry - composite/fragment strings such as
  // ___divider___ were never meant to resolve here. (The "Layout N"/
  // "3D-model N" dynamically-numbered buttons used to be this kind of
  // unresolvable label too, until both were converted to individual
  // literal putAction(...) calls with their own commands.json entries -
  // see actions.pde.)
  void showMenuItemHint (String label) {
    if (label == null) return;

    String summary = lookupCommandSummary(label);
    if (summary != null && !summary.equals("")) {
      // Re-drawn unconditionally every time this row is the selected one
      // on a drawChildMenu() pass - deliberately NOT skipped just because
      // label is unchanged from the previous call (an earlier version of
      // this method cached that to avoid redundant redraws, and ended up
      // with the hint disappearing again within a frame or two of first
      // showing it). The reason: drawChildMenu() (below) starts every
      // single redraw with image(pre_screen, 0, pixel_A), restoring the
      // ENTIRE region below the menu bar - menu, viewport, AND the
      // console bar alike, since pre_screen was captured as get(0,
      // pixel_A, width, height - pixel_A) - back to how it looked the
      // instant this dropdown first opened. That wipes any hint of ours
      // right back out on every subsequent redraw of the SAME still-open
      // dropdown (e.g. every further mouseMoved() event while hovering
      // the same row, or every keyboard-nav step), whether or not the
      // hovered label actually changed - so the redraw has to happen
      // every time too, not just on the first landing on a row.
      //
      // UI_consoleBar.drawDirective() sets its own textSize (and
      // textAlign/fill) for the hint line and never restores them -
      // harmless for its usual callers, where it's the last thing drawn
      // that frame, but this call happens mid-dropdown, with this row's
      // own label (and every row after it in drawChildMenu()'s loop)
      // still to draw. pushStyle()/popStyle() (the same save/restore
      // idiom already used elsewhere - mouseClicked.pde, uiRollout.pde,
      // drawViewport2DLayers.pde) saves this menu's current style before
      // the call and restores it right after, so the console bar's own
      // larger hint-line textSize can't leak into this or any later row.
      pushStyle();
      UI_consoleBar.drawDirective(summary, false);
      popStyle();
      this.hintCurrentlyShown = true;

      // UI_menuBar.draw() (this method's own ultimate caller) only runs
      // when this.update is already true (just above) - and nothing
      // re-sets that purely from the mouse sitting still over an already-
      // hovered row (mouseMoved() only revise()s on an actual mouseX/
      // mouseY change). So a long summary's horizontal auto-scroll
      // (UI_consoleBar.drawDirective()'s own "Horizontal auto-scroll"
      // comment) would freeze mid-cycle the moment the mouse stops
      // moving, even briefly - looking broken, not paused. Same fix as
      // uiRollout.pde's showOrClearSpinnerHelpHint(): re-arm exactly one
      // more frame for exactly as long as the scroll is still actually in
      // progress, never once it's finished holding at the end, and never
      // for a summary that already fit on one line.
      if (UI_consoleBar.isScrollAnimating()) this.revise();
    } else {
      this.clearMenuItemHintIfShown();
    }
  }

  // Blanks the console bar's hint line (UI_consoleBar.drawEmptyDirective(),
  // the same call solarchvision_bim.pde's own startup clear uses) - but
  // only if hintCurrentlyShown says it's actually our own hint showing,
  // never a real command's own directive line. Called whenever hover
  // leaves every row of an open dropdown (drawChildMenu(), below) and
  // whenever the dropdown closes entirely (deselect(), below).
  //
  // drawEmptyDirective(), like drawDirective() itself, sets textSize
  // (via drawDirective("", true)) and never restores it - same leak as
  // the one pushStyle()/popStyle() guards against above, just reached
  // from the no-summary branch instead of the summary-found one. Any
  // row with no commands.json entry at all (every dynamic, per-project
  // data-layer name - "Ceiling Height" and the like, never a fixed
  // string in source - unlike the 11 "developed layer" options just
  // added) hits exactly this path on every hover, so without its own
  // pushStyle()/popStyle() here too, textSize leaked and compounded
  // (1.15x per hit) into every row drawn afterward, in that frame and
  // every one after - the reported "textSize suddenly increased for
  // all Layers" after hovering "Ceiling Height" then "Wind power".
  void clearMenuItemHintIfShown () {
    if (this.hintCurrentlyShown) {
      pushStyle();
      UI_consoleBar.drawEmptyDirective();
      popStyle();
      this.hintCurrentlyShown = false;
    }
  }

  // ---------------------------------------------------------------------
  // Layout constants
  // ---------------------------------------------------------------------

  static final float PARENT_TEXT_SIZE_FACTOR = 1.15;
  static final float CHILD_ROW_HEIGHT_FACTOR = 0.85;

  static final int HOVER_COLOR_R = 255;
  static final int HOVER_COLOR_G = 127;
  static final int HOVER_COLOR_B = 0;

  // Background tint for each of the six schedule-status "Select All ..."
  // row families under PARENT_SELECT_ALL ("%") - see statusRowColor()
  // and drawChildRow(), below. One hue per status, in the same
  // red/yellow/green/gray/blue/orange order the six status blocks
  // themselves run in (Critical/Delayed/Completed/Not Started/In
  // Progress/On Hold) - Delayed and On Hold each took one of the two
  // original hex options offered for Delayed (amber/orange) rather than
  // introducing a seventh color, since six statuses only need six hues.
  static final int STATUS_CRITICAL_R    = 220, STATUS_CRITICAL_G    =  53, STATUS_CRITICAL_B    =  69; // #DC3545 red
  static final int STATUS_DELAYED_R     = 255, STATUS_DELAYED_G     = 193, STATUS_DELAYED_B     =   7; // #FFC107 yellow
  static final int STATUS_COMPLETED_R   =  40, STATUS_COMPLETED_G   = 167, STATUS_COMPLETED_B   =  69; // #28A745 green
  static final int STATUS_NOT_STARTED_R = 108, STATUS_NOT_STARTED_G = 117, STATUS_NOT_STARTED_B = 125; // #6C757D gray
  static final int STATUS_IN_PROGRESS_R =   0, STATUS_IN_PROGRESS_G = 123, STATUS_IN_PROGRESS_B = 255; // #007BFF blue
  static final int STATUS_ON_HOLD_R     = 253, STATUS_ON_HOLD_G     = 126, STATUS_ON_HOLD_B     =  20; // #FD7E14 orange

  // ---------------------------------------------------------------------
  // Menu data
  // ---------------------------------------------------------------------

  String[][] Items;

  // For each parent (first index) and each of its child rows (second
  // index, matching Items[parent]'s own indices): whether a divider
  // (___divider___) sat directly above that row before
  // cleanDividersFromParent() (below) stripped every divider out of
  // Items entirely. Kept in lockstep with Items by cleanDividersFromParent -
  // never written anywhere else.
  boolean[][] childDividerBeforeRow;

  int LayersID_in_Bar;

  // Looks up whether a given menu item should be drawn "greyed out"
  // (i.e. the feature it toggles is currently hidden/off). Uses the
  // JDK's own java.util.function.BooleanSupplier (a top-level type)
  // rather than a custom nested interface: Processing classes are
  // non-static inner classes of the sketch, and older Java versions
  // don't allow declaring a (implicitly static) member interface
  // inside a non-static inner class.
  HashMap<String, java.util.function.BooleanSupplier> disabledStateByItem;

  UI_menuBar () { // constructor
    this.Items = buildMenuItems();

    // Strip every divider out of every parent's own Items[i] up front,
    // once, right here - see cleanDividersFromParent(), below, for why.
    this.childDividerBeforeRow = new boolean[this.Items.length][];
    for (int i = 0; i < this.Items.length; i++) {
      cleanDividersFromParent(i);
    }

    this.disabledStateByItem = buildDisabledStateLookup();
  }

  // Strips every divider (___divider___) entry out of this.Items[parentIndex],
  // replacing it with a same-shaped array holding only real, selectable
  // child labels, and records where each stripped divider sat into
  // childDividerBeforeRow[parentIndex] (same length and indices as the
  // now-cleaned Items[parentIndex]): childDividerBeforeRow[parentIndex][j]
  // == true means a divider sat directly above child row j.
  //
  // Called once for every parent in the constructor, above, right after
  // buildMenuItems() first populates this.Items, and again whenever a
  // parent's own child list is rebuilt from scratch afterward (just
  // "Layer", via populateLayerMenu() - its own raw, divider-containing
  // array is rebuilt fresh on every call, so it needs re-cleaning every
  // time too).
  //
  // Doing this once, up front, rather than skipping dividers over and
  // over while drawing or navigating (as an earlier version of this
  // code did), means every child row index in Items from here on refers
  // to one real, selectable item - consistently, across every parent -
  // so moveSelection()'s Left/Right (which carries the same child index
  // over to a different parent) lands on the same visual row position
  // in both, regardless of how many dividers either parent happens to
  // have above that point. It also means a divider costs its row no
  // height of its own at all (see drawChildRow(), below) without the
  // rendering or navigation code needing to know dividers ever existed.
  void cleanDividersFromParent(int parentIndex) {
    String[] raw = this.Items[parentIndex];

    ArrayList<String> cleaned = new ArrayList<String>();
    ArrayList<Boolean> dividerBefore = new ArrayList<Boolean>();
    cleaned.add(raw[0]); // the parent tab's own label, untouched
    dividerBefore.add(false); // unused - index 0 isn't a child row

    boolean pendingDivider = false;
    for (int j = 1; j < raw.length; j++) {
      if (isDivider(raw[j])) {
        pendingDivider = true; // remembered, not kept as its own row
      } else {
        cleaned.add(raw[j]);
        dividerBefore.add(pendingDivider);
        pendingDivider = false;
      }
    }

    this.Items[parentIndex] = cleaned.toArray(new String[0]);

    boolean[] flags = new boolean[dividerBefore.size()];
    for (int k = 0; k < flags.length; k++) flags[k] = dividerBefore.get(k);
    this.childDividerBeforeRow[parentIndex] = flags;
  }

  // ---------------------------------------------------------------------
  // Data setup
  // ---------------------------------------------------------------------

  // Canonical parent-tab names. Defined once so every place that needs
  // to recognize a specific tab - buildMenuItems() itself, the
  // Alt+<letter> table (PARENT_SHORTCUTS, below), and the
  // Location/Visibility/Selection toggleKey() calls in
  // buildDisabledStateLookup() - reads the same constant instead of a
  // second, separately-typed copy of the literal that could drift out
  // of sync with a rename. A plain String literal is still a compile-time
  // constant expression, so these can be static even though this is a
  // non-static inner class (unlike PARENT_SHORTCUTS's array, just below).
  static final String PARENT_ABOUT      = "About";
  static final String PARENT_FILE       = "File";
  static final String PARENT_EDIT       = "Edit";
  static final String PARENT_LOCATION   = "Location";
  static final String PARENT_SETUP      = "Setup";
  static final String PARENT_LAYER      = "Layer";
  static final String PARENT_ANALYSIS   = "Analysis";
  static final String PARENT_SHADE      = "Shade";
  static final String PARENT_VIEW       = "View";
  static final String PARENT_VISIBILITY = "Visibility";
  static final String PARENT_CREATE     = "Create";
  static final String PARENT_FX         = "F(x,y)"; // split out of PARENT_CREATE - the parametric-surface family (add_ParametricSurface(), create3D.pde), grouped by their own shared mechanism rather than left mixed into Create's basic-shape list
  static final String PARENT_SELECT     = "Select";
  static final String PARENT_SELECTION  = "Selection";
  static final String PARENT_CONVERT    = "Convert";
  static final String PARENT_MAKE       = "Make";
  static final String PARENT_MODIFY     = "Modify";
  static final String PARENT_MATCH      = "Match";
  static final String PARENT_TRANSFORM  = "Transform";
  static final String PARENT_DELETE     = "Delete";
  static final String PARENT_CAPTURE    = "Capture";
  static final String PARENT_SCHEDULE   = "Schedule";
  static final String PARENT_SELECT_ALL = "%"; // the "Select All ..." family split out of Schedule - see buildMenuItems()'s own comment where this block starts. "$" was the first choice but is reserved for a future Cost feature instead
  static final String PARENT_GUIDE      = "Guide";

  String[][] buildMenuItems() {
    return new String[][] {
    {
      PARENT_ABOUT,
      "SOLARCHVISION-BIM6D",
      "Designed & developed by",
      "Mojtaba Samimi",
      "www.solarchvision.com"
    },
    {
      PARENT_FILE,
      "Hold",
      "Fetch",
      ___divider___,
      "New",
      "Save",
      "Save As",
      "Open",
      ___divider___,
      "Import Commands",
      "Import CityGML",
      "Import DAE",
      "Import DXF",
      "Import gbXML",
      "Import GeoJSON",
      "Import GLB",
      "Import IFC",
      "Import KML",
      "Import LAS",
      "Import OBJ",
      "Import PLY",
      "Import Shapefile",
      "Import STL",
      "Import SVG",
      "Import TopoJSON",
      ___divider___,
      "Export 3D > SCR",
      "Export 3D > RAD",
      "Export 3D > HTML",
      "Export 3D > OBJ",
      "Export 3D > OBJ (date-series)",
      "Export 3D > OBJ (time-series)",
      "Export 3D > DXF",
      "Export 3D > IFC",
      "Export 3D > STL",
      "Export 3D > PLY",
      "Export 3D > LAS",
      "Export 3D > GeoJSON",
      "Export 3D > KML",
      "Export 3D > CityGML",
      "Export 3D > Shapefile",
      "Export 3D > TopoJSON",
      "Export 3D > EPHEMERIS",
      ___divider___,
      "Quit"
    },
    {
      PARENT_EDIT,
      "Undo Scene3D Change",
      "Redo Scene3D Change",
      ___divider___,
      "Undo Viewport3D Change",
      "Redo Viewport3D Change",
      ___divider___,
      "Undo Station Change",
      "Redo Station Change",
      ___divider___,
      "Undo Viewport2D Change",
      "Redo Viewport2D Change",
      ___divider___,
      "Clone Selection (Identical)",
      "Clone Selection (Variation)"
    },
    {
      PARENT_LOCATION,
      "Update Station",
      ___divider___,
      "Use Climate Typical Year",
      "Use Climate Engineering",
      "Use Climate Archive",
      "Use Ensemble Observation",
      "Use NAEFS Forecast",
      "Use Collection of Forecasts",
      ___divider___,
      "Update Climate Typical Year",
      "Update Climate Engineering",
      "Update Climate Archive",
      "Update Ensemble Observation",
      "Update NAEFS Forecast",
      ___divider___,
      "Load Troposphere",
      "Load Terrain Mesh",
      "Load Terrain Texture",
      "Download Terrain Mesh",
      "Download Terrain Texture",
      ___divider___,
      "Download Climate Typical Year",
      "Download Climate Archive",
      "Download Ensemble Observation",
      "Download NAEFS Forecast",
      ___divider___,
      "Show/Hide Climate Typical Year Stations",
      "Show/Hide Climate Typical Year Nearest",
      "Show/Hide Climate Engineering Stations",
      "Show/Hide Climate Engineering Nearest",
      "Show/Hide Climate Archive Stations",
      "Show/Hide Climate Archive Nearest",
      "Show/Hide Ensemble Observation Stations",
      "Show/Hide Ensemble Observation Nearest",
      "Show/Hide NAEFS Forecast Stations",
      "Show/Hide NAEFS Forecast Nearest"
    },
    {
      PARENT_SETUP,
      "Display All Viewports",
      "Enlarge 3D Viewport",
      "Enlarge Map Viewport",
      "Enlarge Time Viewport",
      ___divider___,
      // plotLayoutIndex's full valid range is actually -4..9
      // (viewport2D.pde's own PLOT_SETUP_MODE_COUNT comment), not -2..9
      // - this list was never extended when plotLayoutIndex==-3 (the
      // schedule/calendar layout) was added, so that layout, though
      // fully implemented and already a documented, working action
      // (actions.pde's "Schedule & Climate/Weather Plots", not a
      // numbered "Layout -3" - there's no putAction("Layout -3", ...)
      // to match, by design: see that action's own comment), was
      // reachable only from the command line/scripts or by cycling
      // (Next/Previous Plot Layout), never by clicking anything in
      // this menu. plotLayoutIndex==-4 (the schedule-ONLY, full-
      // viewport2D-space layout, "Full-Space Schedule Plot") was added
      // here from the start, alongside its own action. plotLayoutIndex==9
      // (the sonification piano-roll layout, "Sonification Piano-Roll
      // and Hourly Climate/Weather Plots") was likewise added here from
      // the start, right after ==8's own entry, together with its own
      // combined MIDI+MusicXML-export command right below it - this feature has
      // no menu section of its own yet, and (like "Export P6 XML"
      // sitting under the Schedule menu rather than File > Export 3D,
      // since it isn't a 3D-geometry format either) a chart/data export
      // fits its own feature's menu better than the File menu's "Export
      // 3D >" list, which is specifically 3D-geometry formats. There is
      // no separate "cycle its visualization mode" row here - re-
      // selecting this same layout while already on it does that
      // (actions.pde's own comment on this action explains why).
      "Full-Space Schedule Plot",
      "Schedule & Climate/Weather Plots",
      // The two schedule layouts (-4/-3, schedule-only and schedule-
      // plus-climate) are their own pair, distinct in kind from every
      // layout below (Impact's two Direct Solar entries, the Default+
      // chart layouts, and the sonification piano-roll) - a divider
      // here groups them apart from that list, the same way the
      // sonification trio now gets its own divider further down.
      ___divider___,
      "Direct Solar Energy Along Sun-Path Cycles",
      "Direct Solar Effects Along Sun-Path Cycles",
      "Default Hourly and Daily Climate/Weather Plots",
      "Solar Energy-Based Hourly and Daily Climate/Weather Plots",
      "Solar Effects-Based Hourly and Daily Climate/Weather Plots",
      "Wind-Based Hourly and Daily Climate/Weather Plots",
      "Probabilistic Hourly and Daily Temperature Plots",
      "Scenario-Based Hourly Climate/Weather Temperature Patterns",
      "Scenario-Based Hourly Climate/Weather Wind Speed Patterns",
      "Various Hourly Climate/Weather Element Patterns",
      "Hourly and Daily Direct and Diffuse Solar Patterns",
      // A divider on top of this pair, not just below it, so the
      // sonification feature's own 2 commands (switch to the layout -
      // re-selecting it also cycles its visualization mode - and export
      // it) read as one grouped unit rather than just one more "Layout
      // N" row blending into the plain layout-switch list above. Only
      // the forward cycle rides along with the layout-select row;
      // "Next/Previous Sonification Visualization Mode" deliberately
      // aren't listed here too, same as "Next/Previous Graph Index"/
      // "Next/Previous Plot Layout" never getting their own menu rows
      // either (Ctrl+Right/Left-only, like these).
      ___divider___,
      "Sonification Piano-Roll and Hourly Climate/Weather Plots",
      // "Next Sonification Melody Shape" (actions.pde) IS listed here,
      // unlike "Next/Previous Sonification Visualization Mode" just
      // above - that pair's own Ctrl+Right/Left route (viewport2D.pde)
      // is the reason THEY stay menu-free; this one has no keyboard
      // route at all (that same action's own comment explains why no
      // spare key combo was free to repurpose for it), so without a menu
      // row it would be reachable only from scripts, not from a click.
      "Next Sonification Melody Shape",
      "Export Sonification > Well-Tempered Variations",
      ___divider___,
      "Single Sphere Test Model",
      "Simple Hip-Roof Box House",
      "Tiered Box Building",
      "House with Slopes on East and West Sides",
      "House with Slopes on North and South Sides",
      "House with Flanking Domes",
      "Three Solid Domes of Varying Size",
      "Parametric Surface Model",
      "Polygon Hyperboloid Model",
      "YC Book Building Complex",
      "One Horizontal Section"
    },
    {
      PARENT_LAYER
      // Parameters are added here later in the process.
    },
    {
      PARENT_ANALYSIS,
      "Prebake Viewport",
      "Prebake Selected Sections",
      ___divider___,
      "Skin Potential (Active)",
      "Skin Potential (Passive)",
      ___divider___,
      "Pose Potential (Active)",
      "Pose Potential (Passive)",
      ___divider___,
      "Hourly Sun (Active)",
      "Hourly Sun (Passive)",
      ___divider___,
      "Sun Path (Active)",
      "Sun Path (Passive)",
      ___divider___,
      "Wind Pattern (Active)",
      "Wind Pattern (Passive)",
      "Run 3D Wind Model",
      ___divider___,
      "Process Solid Impact on Selected Sections",
      "Process Active Impact on Selected Sections",
      "Process Passive Impact on Selected Sections"
    },
    {
      PARENT_SHADE,
      "Shade Viewport",
      "Unshade Viewport",
      ___divider___,
      "Active Shade",
      "Passive Shade",
      ___divider___,
      "Shade Surface Wire",
      "Shade Surface White",
      "Shade Surface Materials",
      ___divider___,
      "Shade Global Solar",
      "Shade Vertex Solar",
      ___divider___,
      "Shade Vertex Solid",
      "Shade Vertex Elevation",
      ___divider___,
      "Shade Face Area",
      "Shade Face Phase Ratio",
      "Shade Face Phase Ratio Overlay"
    },
    {
      PARENT_VIEW,
      "Camera View",
      ___divider___,
      "Top",
      "Front",
      "Left",
      "Back",
      "Right",
      "Bottom",
      "S.W.",
      "S.E.",
      "N.E.",
      "N.W.",
      ___divider___,
      "Perspective",
      "Orthographic",
      ___divider___,
      "Zoom",
      "Default Zoom",
      "Look at Origin",
      "Look at Cursor",
      "Look at Selection",
      "Dolly to Fit Selection",
      "Zoom to Fit Selection",
      "Pan",
      "PanX",
      "PanY",
      "TerrainOrbit",
      "Orbit",
      "OrbitXY",
      "OrbitZ",
      "CameraRoll",
      "CameraRollXY",
      "CameraRollZ",
      "TargetRoll",
      "TargetRollXY",
      "TargetRollZ",
      "TruckX",
      "TruckY",
      "TruckZ",
      "DistZ",
      "DistMouseXY",
      "CameraDistance",
      "3DModelSize",
      "SkydomeSize"
    },
    {
      PARENT_VISIBILITY,
      "Show/Hide Terrain Mesh",
      "Show/Hide Terrain Texture",
      "Show/Hide Terrain Vertices",
      "Show/Hide Terrain Depth",
      ___divider___,
      "Show/Hide Vertices",
      "Show/Hide Edges",
      "Show/Hide Normals",
      "Show/Hide Leaves",
      ___divider___,
      "Show/Hide Model1Ds",
      "Show/Hide Model2Ds",
      "Show/Hide Polylines",
      "Show/Hide Faces",
      "Show/Hide Solids",
      "Show/Hide Cameras",
      "Show/Hide Sections",
      ___divider___,
      "Show/Hide Sky",
      "Show/Hide Sun Grid",
      "Show/Hide Sun Path",
      "Show/Hide Sun Pattern",
      "Show/Hide Sun Surface",
      "Show/Hide Moon Surface",
      "Show/Hide Planets",
      "Show/Hide Troposphere",
      "Show/Hide Earth Surface",
      ___divider___,
      "Show/Hide Solar Section",
      "Show/Hide Solid Section",
      "Show/Hide Wind Flow",
      ___divider___,
      "Reverse Visibility of All Faces",
      "Hide All Faces",
      "Hide Selected Faces",
      "Unhide Selected Faces",
      "Unhide All Faces",
      "Isolate Selection",
      ___divider___,
      "Reverse Visibility of All Polylines",
      "Hide All Polylines",
      "Hide Selected Polylines",
      "Unhide Selected Polylines",
      "Unhide All Polylines"
    },
    {
      PARENT_CREATE,
      "Begin New Group at Origin",
      "Begin New Group at Pivot",
      ___divider___,
      "Section",
      "Camera",
      ___divider___,
      "Box",
      "Cone",
      "Cushion",
      "Cylinder",
      "Sphere",
      "Octahedron",
      "Icosahedron",
      "Tetrahedron",
      "Dodecahedron",
      "Pyramid",
      "Crown",
      "Plane",
      "Surface",
      "Polygon",
      "Extrude",
      ___divider___,
      "House1",
      "House2",
      "House3",
      ___divider___,
      "Solid",
      "Point",
      "Polyline",
      "Spline",
      "Arc",
      ___divider___,
      "1D-Tree",
      "2D-Tree",
      "Person",
      ___divider___,
      "Add People on Land",
      "Add 2D-Trees on Land",
      "Add 1D-Trees on Land"
    },
    {
      PARENT_FX,
      // Flat (square u/v footprint) rippled surfaces.
      "Dome Surface",
      "Egg-Crate Surface",
      "Saddle Surface",
      "Monkey Saddle",
      "Scherk's Surface",
      "Enneper Surface",
      "Tetra Wave Surface",
      "Twisted Paraboloid",
      "Quartic Double Saddle",
      "Product-Sine Ripple",
      "Lissajous Pillow",
      "Four-Spike Crater",
      ___divider___,
      // Same two formulas as above, normalized onto a unit sphere.
      "Tetra Sphere",
      "Grid Sphere",
      ___divider___,
      // Surfaces of revolution - a circular footprint swept around an axis.
      "Torus",
      "Torus Knot",
      "Supertoroid",
      "Seashell",
      "Hyperbolic Disc",
      "Paraboloid Dome",
      "Hyperboloid of Revolution",
      "Catenoid",
      "Tractricoid",
      "Dini's Surface",
      "Double Cone",
      "Rounded Barrel",
      "Pinched Hourglass",
      "Morphing Superellipse Volcano",
      ___divider___,
      // Ruled surfaces - not surfaces of revolution at all.
      "Helicoid",
      "Conoid"
    },
    {
      PARENT_SELECT,
      "Pick Select",
      "Pick Select+",
      "Pick Select-",
      ___divider___,
      "Window Select",
      "Window Select+",
      "Window Select-",
      ___divider___,
      "Select Section",
      "Select Camera",
      "Select Group",
      "Select Solid",
      "Select Model1Ds",
      "Select Model2Ds",
      "Select Polyline",
      "Select Face",
      "Select Vertex",
      "Select TerrainVertex",
      ___divider___,
      "Soft Selection",
      "Invert Selection",
      "Deselect All",
      ___divider___,
      "Select All",
      "Select All Sections",
      "Select All Cameras",
      "Select All Groups",
      "Select All Solids",
      "Select All Model1Ds",
      "Select All Model2Ds",
      "Select All Polylines",
      "Select All Faces",
      "Select All Vertices",
      "Select All Terrain Vertices",
      ___divider___,
      "Select Near Selected Vertices",
      "Select Scene Isolated Vertices"
    },
    {
      PARENT_SELECTION,
      "Show/Hide Selected Solids",
      "Show/Hide Selected Sections",
      "Show/Hide Selected Cameras",
      "Show/Hide Selected Terrain Vertices",
      "Show/Hide Selected Faces",
      ___divider___,
      "Show/Hide Selected Faces Vertex Count",
      "Show/Hide Selected Polylines Vertex Count",
      ___divider___,
      "Show/Hide Selected Vertices",
      "Show/Hide Selected REF Pivot",
      "Show/Hide Selected Group Pivot",
      "Show/Hide Selected Group Edges",
      "Show/Hide Selected Group Box",
      ___divider___,
      "Show/Hide Selected 2D Edges",
      "Show/Hide Selected 1D Edges",
      ___divider___,
      "Show/Hide Modifier Bounding Box",
      ___divider___,
      "Attach Selection to Last Group",
      "Dettach from Groups Selection",
      ___divider___,
      "Group Selection",
      "Ungroup Selection"
    },
    {
      PARENT_CONVERT,
      "Groups >> Faces",
      "Groups >> Vertices",
      "Groups >> Model1Ds",
      "Groups >> Model2Ds",
      "Groups >> Solids",
      "Groups >> Polylines",
      ___divider___,
      "Faces >> Vertices",
      "Vertices >> Faces",
      ___divider___,
      "Polylines >> Vertices",
      "Vertices >> Polylines",
      ___divider___,
      "Faces >> Groups",
      "Vertices >> Groups",
      "Model1Ds >> Groups",
      "Model2Ds >> Groups",
      "Solids >> Groups",
      "Polylines >> Groups",
      ___divider___,
      "Viewport >> Camera",
      "Camera >> Viewport",
      ___divider___,
      "Face >> Section",
      "TerrainMesh >> Group",
      "TerrainGap >> Group"
    },
    {
      PARENT_MAKE,
      "Triangle Tessellate",
      "Quad Tessellate",
      "Grid Tessellate",
      ___divider___,
      "Equilateral Tiling",
      "Square Tiling",
      "Cairo Tiling",
      "Hexagon Tiling",
      "Rhombille Tiling",
      ___divider___,
      "Rhombitrihexagon Tiling",
      "Truncated Hexagon Tiling",
      "Trihexagon Tiling",
      "Truncated Square Tiling",
      "Truncated Trihexagon Tiling",
      "Snub Square Tiling",
      ___divider___,
      "Insert Corner Openings",
      "Insert Parallel Openings",
      "Insert Rotated Openings",
      "Insert Edge Openings",
      "Inset Faces",
      "Passive Solar Inset",
      "Cap Holes",
      ___divider___,
      "Extrude Face Edges",
      "Thicken Selected Faces"
    },
    {
      PARENT_MODIFY,
      "Offset(above) Vertices",
      "Offset(below) Vertices",
      "Offset(expand) Vertices",
      "Offset(shrink) Vertices",
      ___divider___,
      "Separate Selected Vertices",
      "Reposition Selected Vertices",
      "Weld Objects Selected Vertices",
      "Weld Scene Selected Vertices",
      "Flatten Selected Terrain Vertices",
      "Relax Selected Vertices",
      "Skew Selected Vertices",
      "Twist Selected Vertices",
      "Bend Selected Vertices",
      "Passive Solar Touch Selected Vertices",
      ___divider___,
      "Relax Selected Group",
      "Skew Selected Group",
      "Twist Selected Group",
      "Bend Selected Group",
      "Passive Solar Touch Selected Group",
      ___divider___,
      "Optimize Faces",
      "Auto-Normal Selected Faces",
      "Auto Phase Ratio Selected Faces",
      "Force Triangulate Selected Faces",
      "Corrugate Selected Faces",
      "Merge Coplanar Faces"
    },
    {
      PARENT_MATCH,
      "Save Current ReferenceBox",
      "Reset Saved ReferenceBox",
      "Use Selection ReferenceBox",
      "Use Origin ReferenceBox",
      ___divider___,
      "PivotX:Minimum",
      "PivotX:Center",
      "PivotX:Maximum",
      "PivotY:Minimum",
      "PivotY:Center",
      "PivotY:Maximum",
      "PivotZ:Minimum",
      "PivotZ:Center",
      "PivotZ:Maximum",
      ___divider___,
      "Pick Seed/Material",
      "Pick tessellation",
      "Pick Layer",
      "Pick Visibility",
      "Pick DegreeMax",
      "Pick TrunkSize",
      "Pick LeafSize",
      "Pick Model1DsProps",
      ___divider___,
      "Assign Seed/Material",
      "Assign tessellation",
      "Assign Layer",
      "Assign Visibility",
      "Assign DegreeMax",
      "Assign TrunkSize",
      "Assign LeafSize",
      "Assign Model1DsProps",
      "Assign Pivot",
      ___divider___,
      "Drop on LandSurface",
      "Drop on ModelSurface (Up)",
      "Drop on ModelSurface (Down)",
      ___divider___,
      "Get dX",
      "Get dY",
      "Get dZ",
      "Get dXYZ",
      "Get dXY"
    },
    {
      PARENT_TRANSFORM,
      "Move",
      "MoveX",
      "MoveY",
      "MoveZ",
      ___divider___,
      "Rotate",
      "RotateX",
      "RotateY",
      "RotateZ",
      ___divider___,
      "Scale",
      "ScaleX",
      "ScaleY",
      "ScaleZ",
      ___divider___,
      "Skew",
      "Twist",
      "Bend",
      ___divider___,
      "Power",
      "PowerX",
      "PowerY",
      "PowerZ",
      ___divider___,
      "Flip Normal",
      "Set-Out Normal",
      "Set-In Normal",
      "Get FirstVertex",
      ___divider___,
      "Change Seed/Material",
      "Change tessellation",
      "Change Layer",
      "Change Visibility",
      "Change Weight",
      "Change DegreeMax",
      "Change BranchTilt",
      "Change BranchTwist",
      "Change BranchRatio",
      "Change TreeBase",
      "Change TrunkSize",
      "Change LeafSize"
    },
    {
      PARENT_DELETE,
      "Delete Selection",
      ___divider___,
      "Strip ExtraParams Selection",
      "Strip ExtraParams Scene",
      ___divider___,
      "Delete Scene Empty Groups",
      "Delete Scene Isolated Vertices",
      "Delete Selection Isolated Vertices",
      ___divider___,
      "Delete All Model1Ds",
      "Delete All Model2Ds",
      "Delete All Groups",
      "Delete All Solids",
      "Delete All Sections",
      "Delete All Cameras",
      "Delete All Faces",
      "Delete All Polylines",
      ___divider___,
      "Delete All"
    },
    {
      PARENT_CAPTURE,
      "Screenshot",
      "Click Screenshot",
      "Drag Screenshot",
      ___divider___,
      "Record Screenshot",
      "Record Time Graph",
      "Record Map Graph",
      "Record Solid Graph",
      "Stop Recording",
      ___divider___,
      "Save JPG Time Graph",
      "Save PNG Time Graph",
      "Save TIFF Time Graph",
      "Save BMP Time Graph",
      "Save PDF Time Graph",
      ___divider___,
      "Save JPG Map Graph",
      "Save PNG Map Graph",
      "Save TIFF Map Graph",
      "Save BMP Map Graph",
      "Save PDF Map Graph",
      ___divider___,
      "Save JPG 3D Graph",
      "Save PNG 3D Graph",
      "Save TIFF 3D Graph",
      "Save BMP 3D Graph",
      "Save JPG 3D Graph (Full-Period)",
      "Save PNG 3D Graph (Full-Period)",
      "Save TIFF 3D Graph (Full-Period)",
      "Save BMP 3D Graph (Full-Period)"
    },
    {
      PARENT_SCHEDULE,
      "Import P6 XML",
      "Export P6 XML",
      ___divider___,
      "Undo Schedule Change",
      "Redo Schedule Change",
      ___divider___,
      "New Root WBS",
      "New Child WBS",
      "New Activity",
      ___divider___,
      "Reschedule",
      "Set Baseline 1",
      "Set Baseline 2",
      ___divider___,
      "New Calendar",
      ___divider___,
      "Compute Critical Path",
      ___divider___,
      "New Resource",
      "Check Resource Overallocation",
      ___divider___,
      "Sync Shading to Activities",
      "Sync Shading to As-Of Date",
      ___divider___,
      "Link Current Selection",
      "Auto Link And Activity From Selected Faces",
      "Draft Schedule From Selected Faces",
      "Auto Link And Activity From Selected Polylines",
      "Draft Schedule From Selected Polylines",
      ___divider___,
      "Attempt Write Reduce Duration Candidates From Selected WBS",
      "Attempt Write Reduce Overallocation Candidates From Selected WBS",
      "Attempt Revise Schedule From Candidate",
      "Select Likely Spatio-Temporal Clashes",
      ___divider___,
      "Put Activity On Hold",
      "Resume Activity",
      ___divider___,
      "Delete Activity",
      "Delete WBS",
      "Purge Deleted Activities"
    },
    {
      // Split out of PARENT_SCHEDULE - every literal "Select All ..."
      // item that was there, plus the Immediate/All Successor/Predecessor
      // quad (kept together as one family even though two of the four
      // aren't literally "Select All ...") and "Filter Non-Critical From
      // Selection" (was "Filter Critical" in Schedule - renamed for
      // clarity: "filter X from Y" conventionally means removing X, and
      // this command keeps the critical entities while removing
      // everything else, so naming what's actually removed avoids
      // reading backwards).
      //
      // Order, chosen deliberately rather than just carried over from
      // Schedule:
      // - Successor/Predecessor first - most accessible spot, for
      //   reaching for them often during plan development - and grouped
      //   by SCOPE (both Immediate pair, then both All/transitive-closure
      //   pair) rather than by direction, since "one hop" vs. "the whole
      //   up/downstream set" is the more useful split to reach for than
      //   "successors" vs. "predecessors"
      // - "Filter Non-Critical From Selection" comes next, in its own
      //   divider-bounded row, since it's a selection-narrowing action
      //   that reads naturally right before the Critical block below it
      // - within each of the six status blocks, entity types run Groups,
      //   Faces, Polylines, Model1Ds, Model2Ds, Solids
      // - the six status blocks run Critical, Delayed, Completed, Not
      //   Started, In Progress, On Hold - deliberately not strict
      //   most-urgent-first: "Critical, Delayed" already carries the
      //   urgency, so the rest isn't stacked to feel more alarming than
      //   it needs to. Completed comes early to give the finished work
      //   room to be seen rather than burying it last.
      //   Completed/Not Started/In Progress stay adjacent as a trio
      //   regardless, since they're one three-way split
      //   of the same As-Of-Date comparison (see this family's own
      //   README.md documentation), not three independent statuses - and
      //   placing In Progress last in that trio means it also lands right
      //   next to On Hold, so glancing at in-progress work doesn't let an
      //   on-hold item slip from view
      PARENT_SELECT_ALL,
      "Select Immediate Successors",
      "Select Immediate Predecessors",
      "Select All Successors",
      "Select All Predecessors",
      ___divider___,
      "Filter Non-Critical From Selection",
      ___divider___,
      "Select All Critical Groups",
      "Select All Critical Faces",
      "Select All Critical Polylines",
      "Select All Critical Model1Ds",
      "Select All Critical Model2Ds",
      "Select All Critical Solids",
      ___divider___,
      "Select All Delayed Groups",
      "Select All Delayed Faces",
      "Select All Delayed Polylines",
      "Select All Delayed Model1Ds",
      "Select All Delayed Model2Ds",
      "Select All Delayed Solids",
      ___divider___,
      "Select All Completed Groups",
      "Select All Completed Faces",
      "Select All Completed Polylines",
      "Select All Completed Model1Ds",
      "Select All Completed Model2Ds",
      "Select All Completed Solids",
      ___divider___,
      "Select All Not Started Groups",
      "Select All Not Started Faces",
      "Select All Not Started Polylines",
      "Select All Not Started Model1Ds",
      "Select All Not Started Model2Ds",
      "Select All Not Started Solids",
      ___divider___,
      "Select All In Progress Groups",
      "Select All In Progress Faces",
      "Select All In Progress Polylines",
      "Select All In Progress Model1Ds",
      "Select All In Progress Model2Ds",
      "Select All In Progress Solids",
      ___divider___,
      "Select All On Hold Groups",
      "Select All On Hold Faces",
      "Select All On Hold Polylines",
      "Select All On Hold Model1Ds",
      "Select All On Hold Model2Ds",
      "Select All On Hold Solids"
    },
    {
      PARENT_GUIDE,
      "Show Keyboard Map",
      "Show Mouse Guide"
    }
  };
  }

  // Opens a parent tab's dropdown by name, the same way clicking that tab
  // would (drawParentTab(), above) - used by the "^<Parent>" command
  // actions (actions.pde's build_allActions()) so every top-level menu is
  // reachable, and its dropdown rendering exercisable by an image test,
  // without driving the mouse. Mirrors drawParentTab()'s own open logic:
  // only grab pre_screen when actually going from closed to open, so
  // calling this while a (possibly different) parent is already open
  // doesn't stomp the snapshot taken when that one was first opened.
  void openParentMenu(String parentName) {
    int index = -1;
    for (int i = 0; i < this.Items.length; i++) {
      if (this.Items[i][0].equals(parentName)) {
        index = i;
        break;
      }
    }
    if (index == -1) return; // unknown parent name - nothing to open

    if (this.selected_parent == -1) {
      pre_screen = get(0, pixel_A, width, height - pixel_A);
    }
    this.selected_parent = index;
    this.selected_child = 0;
    this.revise();
  }

  // Alt+<letter> mnemonic for each parent tab - read by
  // solarchvision_bim.pde's keyPressed() (via openParentMenuByKeyCode(),
  // below) while Alt is held, so each tab is reachable from the keyboard
  // the same way the "^<Parent>" command actions already reach it.
  // Every letter here is unique across the whole bar. Where possible it's
  // a letter that's actually in that parent's own name - several needed
  // a letter other than the first (e.g. Layer -> "Y" since "L" already
  // went to Location, Shade -> "H" since "S" went to Select) to make
  // that work out. "Make" -> "K" is one of these: when this tab was
  // split out of "Modify" it was still named "Faces", and every letter
  // actually in "Faces" was already claimed elsewhere, so it took the
  // nearest unclaimed letter ("K") instead of one from its own name;
  // it was later renamed, first to "Look" and then to "Make" - both
  // names happen to contain "K" too, so the same letter still fits.
  final String[][] PARENT_SHORTCUTS = {
    {"A", PARENT_ABOUT},
    {"F", PARENT_FILE},
    {"E", PARENT_EDIT},
    {"L", PARENT_LOCATION},
    {"U", PARENT_SETUP},
    {"Y", PARENT_LAYER},
    {"N", PARENT_ANALYSIS},
    {"H", PARENT_SHADE},
    {"V", PARENT_VIEW},
    {"B", PARENT_VISIBILITY},
    {"C", PARENT_CREATE},
    {"X", PARENT_FX},
    {"S", PARENT_SELECT},
    {"I", PARENT_SELECTION},
    {"R", PARENT_CONVERT},
    {"K", PARENT_MAKE},
    {"O", PARENT_MODIFY},
    {"M", PARENT_MATCH},
    {"T", PARENT_TRANSFORM},
    {"D", PARENT_DELETE},
    {"P", PARENT_CAPTURE},
    {"J", PARENT_SCHEDULE},
    {"5", PARENT_SELECT_ALL}, // "%" sits above "5" on the keyboard - not a letter from its own name, since its name isn't a word
    {"G", PARENT_GUIDE}
  };

  // Opens the parent tab whose Alt+<letter> shortcut (PARENT_SHORTCUTS,
  // above) matches the given key code (e.g. 70 for 'F', same as the
  // uppercase ASCII value - how java.awt.event.KeyEvent/Processing's
  // KeyEvent report a letter key regardless of Shift). Returns whether a
  // matching shortcut was found, so the caller (solarchvision_bim.pde's
  // keyPressed()) knows whether to consume the keypress.
  boolean openParentMenuByKeyCode(int keyCode) {
    for (String[] entry : PARENT_SHORTCUTS) {
      if (entry[0].charAt(0) == (char) keyCode) {
        openParentMenu(entry[1]);
        return true;
      }
    }
    return false;
  }

  // Where parentName's own Alt+<letter> mnemonic (PARENT_SHORTCUTS,
  // above) falls within parentName itself (case-insensitive), or -1 if
  // parentName isn't a registered parent - used only by drawParentTab(),
  // below, to split a tab's label for highlighting; never to decide
  // which shortcut fires (openParentMenuByKeyCode does that by letter,
  // not by position).
  int mnemonicIndexIn(String parentName) {
    for (String[] entry : PARENT_SHORTCUTS) {
      if (entry[1].equals(parentName)) {
        return parentName.toUpperCase().indexOf(entry[0]);
      }
    }
    return -1;
  }

  // Finds the "Layer" tab and rebuilds its child items from the live
  // layer list plus the fixed set of "developed" analysis layers.
  //
  // Builds into a local array (raw) rather than straight into
  // this.Items[LayersID_in_Bar], and returns that same local array
  // (still holding its own divider entry) rather than
  // this.Items[LayersID_in_Bar] (which cleanDividersFromParent(),
  // above, replaces with a divider-free array of its own, for
  // rendering/navigation). actions.pde's build_allActions() depends on
  // the divider's own position in the array it gets back from this
  // method (to skip it, and to offset the "developed" layers' indices
  // past it) - keeping that a separate, untouched array leaves that
  // logic working exactly as it did before dividers were cleaned out of
  // this.Items itself.
  String[] populateLayerMenu() {
    LayersID_in_Bar = -1;
    for (int i = 0; i < this.Items.length; i++) {
      if (this.Items[i][0].equals(PARENT_LAYER)) {
        LayersID_in_Bar = i;
        break;
      }
    }

    String[] raw = new String[allLayers.length + numberOfDevelopedLayers + 1]; // +1 for the divider
    raw[0] = PARENT_LAYER;

    for (int i = 0; i < allLayers.length; i++) {
      raw[i + 1] = allLayers[i].descriptions[Language_EN];
    }

    int base = allLayers.length;
    raw[base + 0] = ___divider___;
    raw[base + 1] = "Wind power";
    raw[base + 2] = "Radiation on solar tracker";
    raw[base + 3] = "Radiation on surface with inclination";
    raw[base + 4] = "Radiation on South surface";
    raw[base + 5] = "Radiation on East surface";
    raw[base + 6] = "Radiation on North surface";
    raw[base + 7] = "Radiation on West surface";
    raw[base + 8] = "Radiation on S.E. surface";
    raw[base + 9] = "Radiation on N.E. surface";
    raw[base + 10] = "Radiation on N.W. surface";
    raw[base + 11] = "Radiation on S.W. surface";

    this.Items[LayersID_in_Bar] = raw;
    cleanDividersFromParent(LayersID_in_Bar);

    return raw;
  }

  // Builds the lookup used to grey out toggle-style menu items whose
  // underlying feature is currently switched off.
  HashMap<String, java.util.function.BooleanSupplier> buildDisabledStateLookup() {
    HashMap<String, java.util.function.BooleanSupplier> map = new HashMap<String, java.util.function.BooleanSupplier>();

    // "Location" menu
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Ensemble Observation Stations"),   () -> WORLD.ensembleObservationDisplayAll == 0);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Ensemble Observation Nearest"),    () -> !WORLD.ensembleObservationDisplayNear);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide NAEFS Forecast Stations"),  () -> WORLD.naefsForecastDisplayAll == 0);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide NAEFS Forecast Nearest"),   () -> !WORLD.naefsForecastDisplayNear);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Engineering Stations"), () -> WORLD.climateEngineeringDisplayAll == 0);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Engineering Nearest"),  () -> !WORLD.climateEngineeringDisplayNear);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Archive Stations"), () -> WORLD.climateArchiveDisplayAll == 0);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Archive Nearest"),  () -> !WORLD.climateArchiveDisplayNear);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Typical Year Stations"), () -> WORLD.climateTypicalYearDisplayAll == 0);
    map.put(toggleKey(PARENT_LOCATION, "Show/Hide Climate Typical Year Nearest"),  () -> !WORLD.climateTypicalYearDisplayNear);

    // "Visibility" menu
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Terrain Mesh"),     () -> !Terrain.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Terrain Texture"),  () -> !Terrain.displayTexture);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Terrain Vertices"),   () -> !Terrain.displayPoints);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Terrain Depth"),    () -> !Terrain.displayDepth);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Vertices"),      () -> !allPoints.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Edges"),         () -> !allFaces.displayEdges);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Normals"),       () -> !allFaces.showNormalLines);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Leaves"),        () -> !allModel1Ds.displayLeaves);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Model1Ds"),      () -> !allModel1Ds.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Model2Ds"),      () -> !allModel2Ds.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Polylines"),     () -> !allPolylines.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Faces"),         () -> !allFaces.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Solids"),        () -> !allSolids.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sections"),      () -> !allSections.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Cameras"),       () -> !allCameras.displayAll);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sky"),           () -> !Sky3D.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sun Grid"),      () -> !Sun3D.displayGrid);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sun Path"),      () -> !Sun3D.displayPath);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sun Pattern"),   () -> !Sun3D.displayPattern);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Sun Surface"),   () -> !Sun3D.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Moon Surface"),  () -> !Moon3D.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Planets"),      () -> !AllPlanets3D.display);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Earth Surface"), () -> !Earth3D.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Troposphere"),   () -> !Tropo3D.displaySurface);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Solar Section"), () -> !allSolarImpacts.displayImage);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Solid Section"), () -> !allSolidImpacts.displayImage);
    map.put(toggleKey(PARENT_VISIBILITY, "Show/Hide Wind Flow"),     () -> !allWindFlows.displayAll);

    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Solids"),                 () -> !Select3D.solidDisplayEdges);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Sections"),               () -> !Select3D.sectionDisplayEdges);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Cameras"),                () -> !Select3D.cameraDisplayFrustum);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Terrain Vertices"),             () -> !Select3D.terrainDisplayVertices);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Faces"),                  () -> !Select3D.faceDisplayEdges);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Polylines Vertices"),     () -> !Select3D.polylineDisplayVertices);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Faces Vertex Count"),     () -> !Select3D.faceDisplayVertexSelection);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Polylines Vertex Count"), () -> !Select3D.polylineDisplayVertexSelection);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Vertices"),               () -> !Select3D.vertexDisplayMarkers);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected REF Pivot"),              () -> !Select3D.pivotDisplayReference);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Group Pivot"),            () -> !Select3D.groupDisplayPivot);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Group Edges"),            () -> !Select3D.groupDisplayEdges);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected Group Box"),              () -> !Select3D.groupDisplayBox);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected 2D Edges"),               () -> !Select3D.model2DDisplayBounds);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Selected 1D Edges"),               () -> !Select3D.model1DDisplayBounds);
    map.put(toggleKey(PARENT_SELECTION, "Show/Hide Modifier Bounding Box"),           () -> !Select3D.modifierDisplayBoundingBox);

    return map;
  }

  String toggleKey(String parentLabel, String childLabel) {
    return parentLabel + "\u0000" + childLabel;
  }

  boolean isItemDisabled(int parentIndex, int childIndex) {
    java.util.function.BooleanSupplier state = disabledStateByItem.get(toggleKey(this.Items[parentIndex][0], this.Items[parentIndex][childIndex]));
    return (state != null) && state.getAsBoolean();
  }

  // null-safe: a divider entry is only ever ___divider___ itself, never
  // null - but ___divider___'s own initializer (uiMenuBar.pde) runs
  // after globalVariables.pde's own `UI_menuBar = new UI_menuBar();`
  // field initializer does (see MenuItemReachabilityTest.java's own
  // header comment on this), so buildMenuItems() briefly bakes in a
  // literal Java null everywhere ___divider___ is written, the one time
  // UI_menuBar gets built this way - cleanDividersFromParent(), below,
  // runs right there in the constructor, so it's the one caller that
  // actually sees this. Treating null as "not a divider" here means
  // that harmless, soon-to-be-discarded instance (solarchvision_bim.pde's
  // own setup() builds a second, fully-valid one before the real app
  // ever draws a menu) just keeps a few placeholder rows instead of
  // crashing outright.
  boolean isDivider(String label) {
    return (label != null) && (label.charAt(0) == DIVIDER_MARK);
  }

  // Background tint for one row of the open dropdown - drawChildRow(),
  // below, draws this (when non-null) as an inset rectangle behind the
  // row's own text. Only ever non-null for a row under PARENT_SELECT_ALL
  // ("%") itself - every other parent tab's rows (including "Compute
  // Critical Path" under PARENT_SCHEDULE, which would otherwise also
  // match the "Critical" check below) stay untinted. Matched by
  // substring rather than by position, so this keeps working however
  // buildMenuItems() ever reorders PARENT_SELECT_ALL's own six status
  // blocks again. "Non-Critical" is checked FIRST and always returns
  // null - "Filter Non-Critical From Selection" itself contains the
  // substring "Critical" and would otherwise be mistaken for a
  // Critical-status row.
  int[] statusRowColor(int parentIndex, String label) {
    if (!PARENT_SELECT_ALL.equals(this.Items[parentIndex][0])) return null;
    if (label.contains("Non-Critical")) return null;
    if (label.contains("Critical"))    return new int[]{ STATUS_CRITICAL_R,    STATUS_CRITICAL_G,    STATUS_CRITICAL_B    };
    if (label.contains("Delayed"))     return new int[]{ STATUS_DELAYED_R,     STATUS_DELAYED_G,     STATUS_DELAYED_B     };
    if (label.contains("Completed"))   return new int[]{ STATUS_COMPLETED_R,   STATUS_COMPLETED_G,   STATUS_COMPLETED_B   };
    if (label.contains("Not Started")) return new int[]{ STATUS_NOT_STARTED_R, STATUS_NOT_STARTED_G, STATUS_NOT_STARTED_B };
    if (label.contains("In Progress")) return new int[]{ STATUS_IN_PROGRESS_R, STATUS_IN_PROGRESS_G, STATUS_IN_PROGRESS_B };
    if (label.contains("On Hold"))     return new int[]{ STATUS_ON_HOLD_R,     STATUS_ON_HOLD_G,     STATUS_ON_HOLD_B     };
    return null;
  }

  // True for a status tint bright enough that black text reads better on
  // it than the white every other row in this menu otherwise uses -
  // standard perceptual-luma weighting, not a straight RGB average.
  // Delayed's own orange is the one status tint this actually flips for;
  // every other status tint stays dark enough for white text like the
  // rest of the menu.
  boolean isLightBackground(int r, int g, int b) {
    return (0.299 * r + 0.587 * g + 0.114 * b) > 150;
  }

  // ---------------------------------------------------------------------
  // Drawing
  // ---------------------------------------------------------------------

  private float currentParentWidth = 0;

  void draw () {
    if (!this.update) return;
    this.updated();

    fill(127);
    noStroke();
    rect(0, 0, width, pixel_A);

    X_control = 0; //0.25 * MessageSize;
    Y_control = 0.5 * pixel_A;

    float cy = Y_control;
    float cr = 0.5 * pixel_A;

    // Pass 1: lay out every tab's (cx, width) and resolve which ONE (if
    // any) the mouse is currently over - entirely before anything is
    // drawn, and without touching this.selected_parent yet.
    //
    // This two-pass split exists specifically to fix a one-frame "two
    // tabs both look selected" bug: the old single-pass version updated
    // this.selected_parent AND rendered each tab's highlight in the very
    // same loop iteration (inside drawParentTab(), below), so a tab
    // EARLIER in iteration order than the newly-hovered tab could render
    // its OWN highlight using the previous frame's still-not-yet-
    // overwritten this.selected_parent value, immediately before the
    // newly-hovered tab (later in iteration order) overwrote it and drew
    // its own highlight too - both visible in the same frame. Moving the
    // mouse from a lower-index tab to a higher-index one (left to right
    // along the bar, e.g. "Location" -> "Setup") hit this every time:
    // the old tab's read happened before the new tab's write. Moving
    // right to left never did, since the new (now lower-index) tab's
    // write happened before the old (higher-index) tab's read, in that
    // same iteration order - exactly the left-to-right-only asymmetry
    // this was reported as.
    float[] cxOf = new float[this.Items.length];
    float[] widthOf = new float[this.Items.length];
    int hovered = -1;
    float cx = X_control;
    for (int i = 0; i < this.Items.length; i++) {
      textSize(PARENT_TEXT_SIZE_FACTOR * MessageSize);
      float w = textWidth(this.Items[i][0]) + 2 * padParentWidth;
      cxOf[i] = cx;
      widthOf[i] = w;
      if (!this.deselecting && !isHoverSuppressed() && isInside(mouseX, mouseY, cx, cy - cr, cx + w, cy + cr)) {
        hovered = i;
      }
      cx += w;
    }

    if (hovered != -1) {
      if (this.selected_parent == -1) {
        pre_screen = get(0, pixel_A, width, height - pixel_A);
        //println("Screen GET!");
      }
      this.selected_parent = hovered;
      this.selected_child = 0;
    }

    // Pass 2: pure rendering, now that this.selected_parent is settled
    // for the whole frame - every tab's own highlight check (inside
    // drawParentTab(), below) reads that one, final value, so at most
    // one tab's highlight (and at most one dropdown) is ever drawn per
    // frame, regardless of which direction the mouse just moved.
    for (int i = 0; i < this.Items.length; i++) {
      currentParentWidth = widthOf[i];

      drawParentTab(i, cxOf[i], cy, cr);

      if (this.selected_parent == i) {
        // drawChildMenu() sets its own textSize(MessageSize) (below, for
        // computeChildMenuWidth()/each row's own label) and never
        // restores it - harmless if the dropdown were the last thing
        // drawn this frame, but every tab AFTER this one in this very
        // loop still has its own drawParentTab() call to come, and
        // drawParentTab() itself never sets textSize - it relies
        // entirely on whatever this loop already set it to (pass 1,
        // above: PARENT_TEXT_SIZE_FACTOR * MessageSize). Without
        // pushStyle()/popStyle() here, every tab drawn after the open
        // dropdown rendered its own label using the dropdown's smaller,
        // un-factored MessageSize instead - text visibly shrunk inside
        // an unchanged (still correctly PARENT_TEXT_SIZE_FACTOR-sized)
        // highlight rectangle - the reported "hovering over menu items
        // shrinks the parent tabs' own text". Same save/restore idiom
        // this file already uses for the exact same leak shape in
        // clearMenuItemHintIfShown()/showMenuItemHintIfNeeded() above.
        pushStyle();
        drawChildMenu(i, cxOf[i], cy, cr);
        popStyle();
      }
    }

    X_clicked = -1;
    Y_clicked = -1;
  }

  // Draws a single top-level tab (e.g. "File", "Edit", ...) - purely
  // rendering: hit-testing and this.selected_parent/selected_child
  // updates happen once, up front, in draw()'s own first pass above.
  void drawParentTab(int i, float cx, float cy, float cr) {
    textAlign(LEFT, CENTER);

    if (this.selected_parent == i) {
      noStroke();
      fill(0, 127, 255);
      float r = 2 * padParentWidth;
      rect(
          cx, cy - cr, currentParentWidth, 2 * cr, // corners
          r, r, r, r // round corners
      );
    }
    String label = this.Items[i][0];
    float textY = cy - 0.125 * MessageSize;

    // While Alt is held and this tab isn't the one already open (that
    // one already renders black-on-blue, distinct enough on its own),
    // pick out its Alt+<letter> mnemonic in black within the otherwise-
    // white label, the way an underlined access key is normally shown -
    // so the shortcuts PARENT_SHORTCUTS/openParentMenuByKeyCode actually
    // handle are visible at a glance, not just documented. Reverts to
    // the single-color label below the moment Alt is released
    // (solarchvision_bim.pde's keyPressed()/keyReleased() keep altHeld,
    // above, in sync and call revise() on every change).
    int mnemonicIndex = (this.altHeld && (this.selected_parent != i)) ? mnemonicIndexIn(label) : -1;

    if (mnemonicIndex != -1) {
      String before = label.substring(0, mnemonicIndex);
      String letter = label.substring(mnemonicIndex, mnemonicIndex + 1);
      String after = label.substring(mnemonicIndex + 1);

      float x = cx + padParentWidth;

      stroke(255);
      fill(255);
      text(before, x, textY);
      x += textWidth(before);

      stroke(0, 0, 255);
      fill(0, 0, 255);
      text(letter, x, textY);
      x += textWidth(letter);

      stroke(255);
      fill(255);
      text(after, x, textY);
    } else {
      stroke(255);
      fill(255);

      if (this.selected_parent == i) {
        stroke(0);
        fill(0);
      }
      text(label, cx + padParentWidth, textY);
    }
  }

  final float padParentWidth = 0.5 * MessageSize;
  final float padChildrenWidth = 0.5 * MessageSize;

  // Draws the dropdown for the currently open parent tab.
  void drawChildMenu(int i, float cx, float cy, float cr) {
    image(pre_screen, 0, pixel_A);
    if (!isHoverSuppressed()) {
      this.selected_child = 0;
    }

    // set textSize here so that textWidth use that
    textSize(MessageSize);
    float widthChildren = computeChildMenuWidth(i);

    // Left-align the dropdown with its parent tab's left edge (cx), same
    // as always - UNLESS that would run the dropdown off the right edge
    // of the screen, in which case right-align it to the tab's own right
    // edge instead. Only a handful of tabs far enough right along the
    // bar with a wide enough dropdown (e.g. "Capture", "Guide") ever hit
    // that case; every other tab keeps opening to the right of its own
    // label exactly as before. Right-aligning (rather than just clamping
    // to the screen edge) keeps the box anchored to its own tab instead
    // of floating free of it, and never runs off-screen itself since no
    // tab's own right edge can be off-screen.
    float boxX = cx;
    if (cx + widthChildren > width) {
      boxX = cx + currentParentWidth - widthChildren;
    }

    // Pass 1: resolve which single row (if any) the mouse is over,
    // entirely before anything is drawn, and update this.selected_child
    // at most once - the exact same two-pass fix as draw()'s own
    // parent-tab loop (see its own comment there for the full
    // explanation), applied here for the identical reason: the old
    // single-pass version updated this.selected_child AND rendered each
    // row's highlight in the very same loop iteration (inside
    // drawChildRow(), below), so a row EARLIER in iteration order than
    // the newly-hovered row could render its own highlight using the
    // previous frame's still-not-yet-overwritten this.selected_child
    // value, immediately before the newly-hovered row (later in
    // iteration order) overwrote it and drew its own highlight too -
    // both visible in the same frame. Moving the mouse downward (into a
    // LATER row) hit this every time; moving upward never did, for the
    // same ordering reason the parent-tab bug was left-to-right-only.
    if (!isHoverSuppressed()) {
      for (int j = 1; j < this.Items[i].length; j++) {
        boolean isHovered = isInside(
          UI_X_moved, UI_Y_moved,
          boxX, ceil(cy - cr + j * pixel_A * CHILD_ROW_HEIGHT_FACTOR) + 1,
          boxX + widthChildren, floor(cy + cr + j * pixel_A * CHILD_ROW_HEIGHT_FACTOR) - 1
        );
        if (isHovered) {
          this.selected_child = j;
        }
      }
    }

    // Pass 2: pure rendering, now that this.selected_child is settled
    // for the whole frame - drawChildRow()'s own highlight check reads
    // that one, final value, so at most one row is ever drawn as
    // selected per frame, regardless of which direction the mouse just
    // moved. Tracks whether any row is the current selection this pass -
    // by mouse hover OR keyboard navigation, since drawChildRow() still
    // returns isSelectedRow (selected_child == j), not just isHovered.
    // drawChildRow() itself can't tell "no row is selected" on its own -
    // each call only knows about its own one row.
    boolean anyRowSelectedThisPass = false;
    for (int j = 1; j < this.Items[i].length; j++) {
      if (drawChildRow(i, j, boxX, cy, cr, widthChildren)) {
        anyRowSelectedThisPass = true;
      }
    }
    if (!anyRowSelectedThisPass) {
      // selected_child == 0 - "the parent tab itself", a legitimate,
      // named state (see clampChild()'s own comment), reached by
      // hovering the tab strip itself (drawParentTab(), above), by
      // Alt+<letter> or a "^<Parent>" command freshly opening this menu
      // (openParentMenu()), or by pressing Up from the first real child
      // row (stepChild()) - show this parent's own "^<Parent>" hint
      // here instead of clearing, the same lookupCommandSummary()
      // mechanism child rows use (commands.json's "^File"/"^Edit"/...
      // entries), falling back to clearMenuItemHintIfShown() itself if
      // that's unmapped too. Deliberately NOT done from drawParentTab():
      // by the time it runs for this frame, selected_child still holds
      // whatever this same draw() call's PREVIOUS pass left it at,
      // since drawChildMenu() - right here, called immediately
      // afterward within the very same pass - is what actually
      // recomputes it for this frame; anything drawParentTab() drew
      // from stale state would just be overwritten moments later by
      // this method anyway.
      this.showMenuItemHint("^" + this.Items[i][0]);
    }
  }

  float computeChildMenuWidth(int parentIndex) {
    float widthChildren = 0;
    for (int j = 1; j < this.Items[parentIndex].length; j++) {
      float estimatedWidth = textWidth(this.Items[parentIndex][j]);
      if (widthChildren < estimatedWidth) widthChildren = estimatedWidth;
    }
    // add padding to both sides
    widthChildren += 2 * padChildrenWidth;

    return widthChildren;
  }

  // Draws one child row of an open dropdown, including hover
  // highlighting and the disabled/greyed-out state. Every row is a
  // real, selectable item - cleanDividersFromParent(), above, has
  // already stripped every divider out of this.Items, so there's no
  // divider case to handle here at all, and every row costs exactly the
  // same, uniform height.
  //
  // Purely rendering - hit-testing and this.selected_child's own update
  // happen once, up front, in drawChildMenu()'s own first pass above,
  // for the same reason drawParentTab() no longer hit-tests itself
  // either (see draw()'s own comment on that).
  //
  // Returns whether this row is the current selection (by mouse hover
  // or keyboard navigation) - drawChildMenu() (above) uses that to know
  // when NO row is selected this pass, so it can clear a stale hint.
  boolean drawChildRow(int i, int j, float cx, float cy, float cr, float widthChildren) {
    float rowTop = cy - cr + pixel_A + (j - 1) * pixel_A * CHILD_ROW_HEIGHT_FACTOR;
    float rowHeight = pixel_A * CHILD_ROW_HEIGHT_FACTOR;

    String label = this.Items[i][j];

    // highlight AND show the hint for the selected row, whether it was
    // selected by mouse hover (just above) or by Up/Down/Left/Right
    // keyboard navigation (moveSelection(), below, which sets
    // selected_child directly while isHoverSuppressed() keeps isHovered
    // false for every row) - selected_child is the one piece of state
    // both paths actually share, so gating the hint on it (rather than
    // only on isHovered, as before) covers both the same way.
    boolean isSelectedRow = (this.selected_child == j);
    if (isSelectedRow) {
      this.showMenuItemHint(label);
      fill(HOVER_COLOR_R, HOVER_COLOR_G, HOVER_COLOR_B);
    } else {
      fill(0, 0, 63, 223);
    }
    noStroke();
    float r = 2 * padParentWidth;
    if(j == 1) {
      rect(
        cx, rowTop, widthChildren, rowHeight,
        r, r, 0, 0 // round corners
      );
    } else if(j < this.Items[i].length - 1) {
      rect(cx, rowTop, widthChildren, rowHeight);
    } else {
      rect(
        cx, rowTop, widthChildren, rowHeight,
        0, 0, r, r // round corners
      );
    }

    // Status-color tint (statusRowColor(), above) - only for a row under
    // PARENT_SELECT_ALL ("%") that names one of the six schedule
    // statuses, and only while this row isn't the hovered/keyboard-
    // selected one (that already gets its own HOVER_COLOR highlight
    // just above, which stays the clearer "this is the active row"
    // signal). Inset by half this dropdown's own corner radius r on
    // each side - small enough to still read as a near-flush colored
    // bar, but enough that it can never poke outside the rounded
    // silhouette the first/last row's own rect() calls above round
    // with that same r.
    int[] statusColor = (this.selected_child == j) ? null : statusRowColor(i, label);
    if (statusColor != null) {
      fill(statusColor[0], statusColor[1], statusColor[2]);
      noStroke();
      rect(cx + 0.5 * r, rowTop, widthChildren - r, rowHeight);
    }

    textAlign(LEFT, CENTER);
    if (this.selected_child == j) {
      stroke(0);
      fill(0);
    } else if (isItemDisabled(i, j)) {
      stroke(127);
      fill(127);
    } else if (statusColor != null && isLightBackground(statusColor[0], statusColor[1], statusColor[2])) {
      stroke(0);
      fill(0);
    } else {
      stroke(255);
      fill(255);
    }

    text(label, cx + padChildrenWidth, rowTop + cr - 0.1 * MessageSize);

    // A divider that used to sit directly above this row, before
    // cleanDividersFromParent() stripped it out of this.Items, left no
    // row of its own to draw it in - draw its line here instead, right
    // on this row's own top edge. Drawn last (after this row's own
    // background/text, just above), it stays on top instead of being
    // covered by them; nothing drawn afterward - the next row down
    // starts a full rowHeight below here - ever touches this exact y
    // again, so it isn't painted over later either.
    if (this.childDividerBeforeRow[i][j]) {
      // Under PARENT_SELECT_ALL ("%") only, where every row around a
      // divider now carries its own status tint, drawing the divider in
      // the dropdown's own plain, untinted row color (rather than this
      // menu's usual bright blue) keeps it from reading as a seventh
      // color competing with the six status tints - it just draws a
      // clean gap between two differently-tinted blocks instead.
      if (PARENT_SELECT_ALL.equals(this.Items[i][0])) {
        stroke(0, 0, 63);
      } else {
        stroke(0, 127, 255);
      }
      strokeWeight(2);
      line(
        cx + padChildrenWidth,                                rowTop,
        cx + padChildrenWidth + widthChildren - 2 * padChildrenWidth, rowTop
      );
      strokeWeight(0);
      noStroke();
    }

    return isSelectedRow;
  }

  // ---------------------------------------------------------------------
  // Keyboard navigation
  // ---------------------------------------------------------------------

  // Once the keyboard moves the selection, mouse hover is ignored until
  // the mouse actually moves again; otherwise a resting mouse pointer
  // would override the keyboard selection on every redraw.
  private boolean keyboardNavigated = false;
  private int keyboardNavigated_X_moved = -1;
  private int keyboardNavigated_Y_moved = -1;

  boolean isHoverSuppressed () {
    return this.keyboardNavigated &&
      (UI_X_moved == this.keyboardNavigated_X_moved) &&
      (UI_Y_moved == this.keyboardNavigated_Y_moved);
  }

  // Returns the next selectable child of parent p starting from
  // `startAt` and moving in direction `dir` (+1 / -1). Dividers are
  // skipped. Index 0 (the parent tab itself, i.e. "no child") is always
  // a valid stop. Returns `startAt` if there is nowhere to go. Not
  // named `from` - a newer Processing preprocessor's grammar treats a
  // bare `from` (and `to`) as a reserved token outside a plain
  // identifier position; see scheduleLinking.pde's own header note on
  // the same fix applied there.
  int stepChild (int p, int startAt, int dir) {
    for (int j = startAt + dir; (j >= 0) && (j < this.Items[p].length); j += dir) {
      if ((j == 0) || !isDivider(this.Items[p][j])) return j;
    }
    return startAt;
  }

  // Clamp child j into parent p's range and make sure it is not a divider.
  int clampChild (int p, int j) {
    j = max(0, min(j, this.Items[p].length - 1));
    if ((j > 0) && isDivider(this.Items[p][j])) {
      int k = stepChild(p, j, -1);
      if ((k == 0) && (j < this.Items[p].length - 1)) {
        int m = stepChild(p, j, 1);
        if (m != j) k = m;
      }
      j = k;
    }
    return j;
  }

  // Handles Up/Down/Left/Right/Enter while a menu is open.
  // Returns true if the key was consumed so that other elements must not
  // process it.
  // --- Continuous key-hold navigation (see viewport3D.pde) ------------------
  // Processing does not forward OS key-repeat events while a key stays
  // held, so Up/Down/Left/Right are re-run once per frame (from draw(),
  // via processHeldKey()) for as long as they remain held. Enter is a
  // discrete/destructive action and must stay single-press only.
  boolean navKeyHeld = false;
  int navKeyCode = 0;
  // Delay-then-repeat, like an OS key-repeat setting, at frameRate(24):
  // ~0.25s before the first repeat, then one step every frame (~24/s).
  static final int NAV_KEY_INITIAL_DELAY_FRAMES = 6;
  static final int NAV_KEY_REPEAT_FRAMES = 1;
  int navKeyFrameCounter = 0;
  boolean navKeyRepeating = false;

  boolean keyPressed (KeyEvent e) {
    if (this.selected_parent == -1) return false;
    if (e.isControlDown() || e.isAltDown()) return false;

    boolean isCoded = (e.getKey() == CODED);
    int code = e.getKeyCode();

    boolean isEnter = !isCoded && ((e.getKey() == ENTER) || (e.getKey() == RETURN));
    boolean isArrow = isCoded && ((code == UP) || (code == DOWN) || (code == LEFT) || (code == RIGHT));

    if (!isEnter && !isArrow) return false;

    if (isEnter) {
      this.runSelectedItem();
      this.deselect();
      X_clicked = -1;
      Y_clicked = -1;
      return true;
    }

    this.navKeyHeld = true;
    this.navKeyCode = code;
    this.navKeyFrameCounter = 0;
    this.navKeyRepeating = false;

    this.moveSelection(code);
    return true;
  }

  // Moves selected_parent / selected_child for one arrow key press.
  // Shared by keyPressed() (first press) and processHeldKey() (repeat).
  void moveSelection (int code) {
    int p = this.selected_parent;
    int c = this.selected_child;

    if (code == DOWN) {
      c = stepChild(p, c, 1);
    } else if (code == UP) {
      c = stepChild(p, c, -1);
    } else if (code == RIGHT) {
      p = min(p + 1, this.Items.length - 1);
      c = clampChild(p, c);
    } else if (code == LEFT) {
      p = max(p - 1, 0);
      c = clampChild(p, c);
    }

    this.selected_parent = p;
    this.selected_child = c;

    this.keyboardNavigated = true;
    this.keyboardNavigated_X_moved = UI_X_moved;
    this.keyboardNavigated_Y_moved = UI_Y_moved;

    this.revise();
  }

  // Called once per frame from the sketch's draw(); re-fires the held
  // arrow key's action for as long as it remains held and the menu is
  // still open.
  void processHeldKey () {
    if (this.navKeyHeld && (this.selected_parent != -1)) {
      this.navKeyFrameCounter++;
      int threshold = this.navKeyRepeating ? NAV_KEY_REPEAT_FRAMES : NAV_KEY_INITIAL_DELAY_FRAMES;
      if (this.navKeyFrameCounter >= threshold) {
        this.navKeyFrameCounter = 0;
        this.navKeyRepeating = true;
        this.moveSelection(this.navKeyCode);
      }
    }
  }

  // Matches the global keyReleased() convention (no KeyEvent overload
  // needed): uses the sketch's global key/keyCode.
  void keyReleased () {
    if (!this.navKeyHeld) return;
    if ((key == CODED) && (keyCode == this.navKeyCode)) {
      this.navKeyHeld = false;
    }
  }

  // Runs the action of the currently selected menu item.
  // Shared by mouse click (mouseClicked.pde) and the Enter key.
  //
  // See isInProgress()'s own comment (globalFunctions.pde) for
  // why this guards against more than just a "bake" now - this is the
  // one place EVERY menu item's own action actually runs (including
  // "New"/"Open"/an import/export/anything that creates or deletes
  // geometry), so it's the single chokepoint that matters most for a
  // LAS import running concurrently on its own thread: without this,
  // a menu click here could run at the exact same time import_objects_
  // LAS() is mutating allPoints/allFaces/allGroups on that other
  // thread - a real data race, not just confusing double-actions.
  void runSelectedItem () {
    if (isInProgress()) return;
    if (this.selected_parent == -1) return;
    if (this.selected_child == 0) return;

    String original_label = this.Items[this.selected_parent][this.selected_child];
    String menu_option = original_label.toLowerCase();

    // Properties > Defaults' own Pick tracking (uiRollout.pde's
    // drawPropertiesDefaultsTab()): a "Pick *" menu item has nothing
    // of its own to stage beforehand - it has to arm immediately, the
    // same as always, since the actual read happens on whatever
    // object the user clicks next in the viewport (mouseClicked.pde's
    // pickOrAssignFaceProperty()/pickOrAssignModel1DProperty()), not
    // on a confirm button here. So this runs the action right away,
    // same as the fallthrough below would, and only additionally asks
    // Defaults to start watching for that pick to land
    // (UI_rollout.trackPickOperation()) so it can show the picked
    // value once it does - never before, since showing a stale
    // leftover value would misrepresent what this click is about to
    // read.
    if ((UI_rollout.parent == UI_rollout.PARENT_PROPERTIES) &&
        (UI_rollout.child == UI_rollout.CHILD_PROPERTIES_DEFAULTS) &&
        UI_rollout.isPickOperation(menu_option)) {
      Action pickAction = allActions.get(menu_option);
      if (pickAction != null) {
        pickAction.run(new String[0]);
      }
      UI_rollout.trackPickOperation(menu_option, original_label);
      return;
    }

    Action action = allActions.get(menu_option);
    if (action != null) {
      action.run(new String[0]);
    }

    // Properties > Defaults' own last-selected tracking (uiRollout.pde's
    // drawPropertiesDefaultsTab()): remembers which Create/Modify menu
    // item - of the curated set with its own relevant defaults,
    // UI_rollout.hasOwnDefaultsFields() - ran most recently, so that
    // tab can show just its own fields next time it's the one showing.
    // Set regardless of which tab is showing right now (unlike the Pick
    // interception above, which only tracks while Defaults already is),
    // so selecting "Box" from some other tab and then switching to
    // Defaults still finds it waiting.
    if (UI_rollout.hasOwnDefaultsFields(menu_option)) {
      UI_rollout.noteOperationSelected(menu_option);
    }
  }

  private boolean deselecting = false;

  void deselect () {
    image(pre_screen, 0, pixel_A);

    this.selected_parent = -1;
    this.selected_child = 0;
    this.keyboardNavigated = false;
    this.revise();

    // Not a call to clearMenuItemHintIfShown(): the image(pre_screen, ...)
    // restore just above already repaints the console bar's own region
    // back to whatever it looked like before this dropdown opened (the
    // snapshot is taken before any hint of ours could have been drawn),
    // so the pixels are already right - this just resets our own
    // bookkeeping to match ("no hint of ours is showing"), so a later,
    // unrelated real command's own directive line isn't mistaken for a
    // leftover hint of ours and wrongly cleared.
    this.hintCurrentlyShown = false;

    deselecting = true;
    this.draw();
    deselecting = false;
  }

  void revise () {
    this.update = true;
  }
  void updated () {
    this.update = false;
  }
}

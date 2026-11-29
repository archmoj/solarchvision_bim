class Faces {

  final static String CLASS_STAMP = "face";

  Faces () { // constructor
    makeEmpty(0);
  }

  boolean displayAll = true;
  boolean showNormalLines = false;
  boolean displayEdges = true;

  int displayTessellation = 2;

  int activeColorScaleIndex = 19; //15; //14;
  int activeColorScaleDirection = 1;
  float activeColorScaleFactor = 0.5; // 0.5*10/0.5 = 10 kWh/m2 at the palette's max swatch (was 0.625, giving 8 kWh/m2)

  int passiveColorScaleIndex = 1;
  int passiveColorScaleDirection = 1;
  float passiveColorScaleFactor = 0.125; // 2.0*(10-5)/0.125 = 80 %kW°C/m2 at the palette's max swatch (was 0.16, giving 62.5)

  // SHADE.Face_Area's own colorScale triple - same role as active/
  // passiveColorScaleIndex above, just for the (non-solar) Area shading
  // mode - same as every other mode's triple, it's meant to be tuned from
  // the rollout/command bar for the model at hand. Style 9 (PAINT.WBGRW)
  // at factor 1 is the project's own chosen starting point; with
  // vertexU_Vertex_Area's direct (non-negative-sandwiched) mapping
  // (shade.pde), factor 1 puts the palette's top swatch at area = 2 (see
  // drawPaletteSegment's own "0.2*q/multiplier" legend, viewport3D.pde).
  int areaColorScaleIndex = 9;
  int areaColorScaleDirection = 0;
  float areaColorScaleFactor = 1;

  // SHADE.Face_PhaseRatio's own colorScale triple. Unlike Area, phaseRatio
  // is already in [0, 1] (the field's own clamp-on-write), so the default
  // factor is 1 - a direct passthrough, see vertexU_Vertex_PhaseRatio's own
  // comment (shade.pde) for why. Style 10 (PAINT.BGR, channel-inverted) is
  // the project's own chosen starting point here.
  int phaseRatioColorScaleIndex = 10;
  int phaseRatioColorScaleDirection = 1;
  float phaseRatioColorScaleFactor = 1;

  // --- WIN3D retained-mode cache -------------------------------------------
  // Orbiting/panning/zooming the WIN3D camera does not change face geometry,
  // material, tessellation or shading - only the view matrix. draw() used to
  // re-tessellate and re-color every face from scratch on every such frame.
  // Instead we build a PShape once and reuse it until something that
  // actually affects the cached geometry/color changes:
  //  - structural/material edits bump winCacheGeneration (see the global
  //    endScene3DChange() in global_functions.pde, already called pervasively
  //    on every create/edit/move/delete/import of faces, so this piggybacks
  //    on an existing, well-established hook rather than adding a new one
  //    that every future mutation site would also have to remember to call)
  //  - solar-array recomputation bumps it too (see calculate_GlobalSolar_
  //    array.pde / calculateVertexSolarArray.pde - those change per-vertex
  //    colors without changing winCacheGeneration via endScene3DChange())
  //  - the handful of cheap scalar knobs below (shading mode, impact type,
  //    display-edges toggle, tessellation level, colorScale params) are
  //    compared frame-to-frame in win3DCache_isValid(), so we don't have to
  //    chase every UI control (sliders, menus, XML load, ...) that can touch
  //    them - there turned out to be a lot of those (valueModifier.pde,
  //    uiRollout.pde, extraCommands.pde, actions.pde, ...).
  int winCacheGeneration = 0;

  PShape win3DCache = null;
  // Edges are deliberately NOT baked into win3DCache as a LINES child PShape
  // - that didn't render reliably (see build_win3DCache()'s comment). They're
  // cached as plain object-space endpoint data instead and replayed each
  // frame through the same immediate-mode beginShape(LINES)/vertex/endShape
  // call that already worked pre-cache - still far cheaper than before,
  // since it skips the tessellation + per-vertex shading lookups, which were
  // the actual expensive part; it just replays already-known line endpoints.
  ArrayList<float[][]> win3DCache_edgePolygons = null;
  int win3DCache_builtGeneration = -1;
  int win3DCache_shadingMode = -1;
  int win3DCache_impactTypeIndex = -1;
  boolean win3DCache_displayEdges = true;
  int win3DCache_displayTessellation = -1;
  int win3DCache_activeColorScaleIndex = -1;
  int win3DCache_activeColorScaleDirection = 0;
  float win3DCache_activeColorScaleFactor = -1;
  int win3DCache_passiveColorScaleIndex = -1;
  int win3DCache_passiveColorScaleDirection = 0;
  float win3DCache_passiveColorScaleFactor = -1;
  int win3DCache_areaColorScaleIndex = -1;
  int win3DCache_areaColorScaleDirection = 0;
  float win3DCache_areaColorScaleFactor = -1;
  int win3DCache_phaseRatioColorScaleIndex = -1;
  int win3DCache_phaseRatioColorScaleDirection = 0;
  float win3DCache_phaseRatioColorScaleFactor = -1;
  int win3DCache_impactDisplayDay = Integer.MIN_VALUE;

  // --- raycasting grid cache (buildFaceGrid(), isIntersectedFaces.pde) ---
  // No longer a separate build pass: with Surface_Base gone, win3DCache's
  // own geometry is always fully tessellated regardless of WIN3D.
  // shadingMode, exactly what the grid needs too - so build_win3DCache()
  // below populates these flat, raw/unscaled lists in the very same loop
  // that builds the PShape chunks, from the very same subFace[s] values,
  // instead of a second independent walk re-deriving identical geometry.
  // addToFaceGrid() just makes sure win3DCache itself is current (the
  // same mechanism draw() already uses) and copies whatever that build
  // produced - these lists are tree-local indices, offset into the
  // global entirePointsX/Y/Z/entireFaces on copy, since those are rebuilt
  // fresh on every call to buildFaceGrid().
  ArrayList<Float> win3DCache_gridPointsX = new ArrayList<Float>();
  ArrayList<Float> win3DCache_gridPointsY = new ArrayList<Float>();
  ArrayList<Float> win3DCache_gridPointsZ = new ArrayList<Float>();
  ArrayList<int[]> win3DCache_gridFaces = new ArrayList<int[]>();

  // Whether a face with this material should be left out of the
  // raycasting grid (win3DCache_gridPoints*/win3DCache_gridFaces below,
  // and so entirePointsX/Y/Z/entireFaces once addToFaceGrid() copies
  // them in): since the grid is what shadow-casting/receiving and every
  // other ray/intersection test in isIntersectedFaces.pde actually
  // reads, a face excluded here simply never participates in either,
  // while still drawing normally (see build_win3DCache()'s own use of
  // this, right where it decides whether to add a face's points to the
  // grid). Two cases:
  //   - IFC_MATERIAL_INDOOR_SPACE or IFC_MATERIAL_OUTDOOR_SPACE (an
  //     IfcSpace's own room/zone volume, interior or exterior - not real
  //     building fabric either way - see those constants' own comments
  //     in importIfc.pde) are always excluded, regardless of
  //     cameraInsideASpace.
  //   - IFC_MATERIAL_GLASS is excluded only while the camera itself is
  //     inside one of the INDOOR spaces specifically (see
  //     isPointInsideAnySpaceBoundingBox() below - it only looks at
  //     IFC_MATERIAL_INDOOR_SPACE, on purpose; an outdoor space is still
  //     outdoors - and build_win3DCache()'s own computation of
  //     cameraInsideASpace, once per build rather than once per face):
  //     looking out from inside a room, a window's own glass shouldn't
  //     block a ray the way an opaque wall would - but looking at the
  //     building from outside (an exterior space included), that same
  //     glass should still read as something solid enough to
  //     cast/receive a shadow, the same as any other face.
  // Pulled out as its own small, pure method - rather than left inline
  // in build_win3DCache(), which needs a real graphics context
  // (createShape(GROUP)) and so isn't unit-testable as-is - so this one
  // decision can be tested on its own.
  boolean excludedFromFaceGrid (int material, boolean cameraInsideASpace) {
    if (material == IFC_MATERIAL_INDOOR_SPACE) return true;
    if (material == IFC_MATERIAL_OUTDOOR_SPACE) return true;
    if (material == IFC_MATERIAL_GLASS && cameraInsideASpace) return true;
    return false;
  }

  // Whether (px,py,pz) - in the same raw/unscaled coordinate space as
  // allPoints and the raycasting grid itself, e.g. WIN3D.
  // cameraPositionScaled() rather than WIN3D.cameraX/Y/Z directly -
  // falls inside the axis-aligned bounding box of any one contiguous run
  // of IFC_MATERIAL_INDOOR_SPACE faces specifically - an outdoor space
  // (IFC_MATERIAL_OUTDOOR_SPACE) is deliberately never checked here: the
  // only thing this feeds is excludedFromFaceGrid()'s own glass
  // exception above, and standing in an exterior space is still standing
  // outside the building, where a window ought to keep behaving like a
  // solid, shadow-casting surface. Not a true point-in-polyhedron test -
  // computing one properly, for a room that might not even be convex, is
  // a materially harder problem than this needs (the same "serious
  // computational-geometry undertaking, well out of scope" tradeoff
  // importIfc.pde's own header comment already makes for a true
  // Boolean solid difference) - a bounding box is a cheap, good-enough
  // stand-in for "is the camera roughly inside this room". Each
  // contiguous run of IFC_MATERIAL_INDOOR_SPACE faces is treated as one
  // room's own faces, since that's how importIfc.pde actually
  // writes them - one run per imported IfcSpace, back to back, never
  // interleaved with another product's own faces.
  boolean isPointInsideAnySpaceBoundingBox (float px, float py, float pz) {
    int f = 0;
    while (f < this.nodes.length) {
      if (this.getMaterial(f) != IFC_MATERIAL_INDOOR_SPACE) {
        f++;
        continue;
      }

      float minX = FLOAT_huge, minY = FLOAT_huge, minZ = FLOAT_huge;
      float maxX = -FLOAT_huge, maxY = -FLOAT_huge, maxZ = -FLOAT_huge;

      int runEnd = f;
      while (runEnd < this.nodes.length && this.getMaterial(runEnd) == IFC_MATERIAL_INDOOR_SPACE) {
        for (int j = 0; j < this.nodes[runEnd].length; j++) {
          int vNo = this.nodes[runEnd][j];
          float x = allPoints.getX(vNo);
          float y = allPoints.getY(vNo);
          float z = allPoints.getZ(vNo);
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          if (z < minZ) minZ = z;
          if (z > maxZ) maxZ = z;
        }
        runEnd++;
      }

      if (px >= minX && px <= maxX && py >= minY && py <= maxY && pz >= minZ && pz <= maxZ) {
        return true;
      }

      f = runEnd;
    }
    return false;
  }

  void addToFaceGrid () {

    if (!this.win3DCache_isValid()) {
      this.win3DCache = this.build_win3DCache();
      this.win3DCache_recordState();
    }

    int offset = entirePointsX.size();

    int numPoints = this.win3DCache_gridPointsX.size();
    for (int p = 0; p < numPoints; p++) {
      entirePointsX.add(this.win3DCache_gridPointsX.get(p));
      entirePointsY.add(this.win3DCache_gridPointsY.get(p));
      entirePointsZ.add(this.win3DCache_gridPointsZ.get(p));
    }

    int numFaces = this.win3DCache_gridFaces.size();
    for (int fIdx = 0; fIdx < numFaces; fIdx++) {
      int[] localFace = this.win3DCache_gridFaces.get(fIdx);
      int[] newFace = new int[localFace.length];
      for (int s = 0; s < localFace.length; s++) {
        newFace[s] = localFace[s] + offset;
      }
      entireFaces.add(newFace);
    }
  }


  int[][] nodes;
  int[][] options;

  // One opaque JSON-encoded blob of arbitrary extra named fields per
  // face (e.g. name, percentCompleted - see the architecture discussion
  // this implements), default "" same as every brand-new row below.
  // Parsed/serialized lazily and only on demand (getExtraParamsObject()/
  // setExtraParamsObject(), below) - to_XML()/from_XML() and every
  // mutation site here move the raw string verbatim, the same as any
  // other field, so undo/redo (built on to_XML()/from_XML() already -
  // undoRedoScene3D.pde) and every array resize below never touch JSON
  // at all.
  String[] extraParams;

  // A per-face completion fraction, 0..1, independent of (and NOT
  // folded into) extraParams - see the design discussion this
  // implements: a typed, bounded, directly-editable field (mirroring
  // Material/Layer/Weight's own getter/setter + Modify-Selected-Spinner
  // treatment) rather than freeform JSON, since it's meant to be
  // readable/settable/filterable the same reliable way those are.
  // Parallel array, same "one entry per face, same length as nodes/
  // options" contract and same defensive-read/ensurePhaseRatioLength()
  // self-heal as extraParams above - see getPhaseRatio()'s/
  // ensurePhaseRatioLength()'s own comments.
  float[] phaseRatio;

  void makeEmpty (int n) {
    beginScene3DChange();

    this.nodes = new int [n][0];
    this.options = new int [n][6];
    this.extraParams = new String [n];
    java.util.Arrays.fill(this.extraParams, "");
    this.phaseRatio = new float [n];
    java.util.Arrays.fill(this.phaseRatio, 1); // default phaseRatio is 1 (complete) - see getPhaseRatio()'s own comment for why

    if (allGroups != null) {
      for (int q = 0; q < allGroups.num; q++) {
        allGroups.Faces[q][0] = 0;
        allGroups.Faces[q][1] = -1;
      }
    }

    if (Select3D != null) {
      Select3D.deselect_Groups();
      Select3D.deselect_Faces();
    }

    endScene3DChange();
  }


  int getMaterial (int n) {
    return this.options[n][0];
  }

  int getTessellation (int n) {
    return this.options[n][1];
  }

  int getLayer (int n) {
    return this.options[n][2];
  }

  int getVisibility (int n) {
    return this.options[n][3];
  }

  int getWeight (int n) {
    return this.options[n][4];
  }

  int getClose (int n) {
    return this.options[n][5];
  }

  void setMaterial (int n, int material) {
    this.options[n][0] = material;
  }

  void setTessellation (int n, int tessellation) {
    this.options[n][1] = tessellation;
  }

  void setLayer (int n, int layer) {
    this.options[n][2] = layer;
  }

  void setVisibility (int n, int visibility) {
    this.options[n][3] = visibility;
  }

  void setWeight (int n, int weight) {
    this.options[n][4] = weight;
  }

  void setClose (int n, int close) {
    this.options[n][5] = close;
  }

  // Defensive against extraParams being shorter than nodes/options (or
  // null) at the time of the call - never throws, just reads as "no
  // extra params" past the end, same as a genuinely-empty entry would.
  // This can legitimately happen: plenty of call sites (several of this
  // class's own unit tests included) replace this.nodes/this.options
  // directly, wholesale, without extending every parallel array in
  // lockstep - ensureExtraParamsLength() (below) is what a structural
  // splice/delete calls to self-heal that before it would otherwise
  // slice/concat extraParams at a length nodes/options have already
  // moved past; this getter is what every ordinary read stays safe
  // through in the meantime.
  String getExtraParams (int n) {
    if (this.extraParams == null || n < 0 || n >= this.extraParams.length) return "";
    return this.extraParams[n];
  }

  void setExtraParams (int n, String json) {
    this.extraParams[n] = json;
  }

  // Pads (or, in principle, trims) extraParams to exactly this.nodes'
  // own current length, filling any new/missing entries with "" - see
  // getExtraParams()'s own comment on why this can be needed at all.
  // Called once, up front, by any structural operation below that's
  // about to subset()/concat()/removeIndices() extraParams alongside
  // nodes/options, so that operation can safely assume matching lengths
  // from here on, rather than every such call separately guarding against
  // a mismatch it didn't cause.
  void ensureExtraParamsLength () {
    if (this.extraParams != null && this.extraParams.length == this.nodes.length) return;
    String[] resized = new String[this.nodes.length];
    int copyLen = (this.extraParams == null) ? 0 : min(this.extraParams.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.extraParams[i];
    for (int i = copyLen; i < resized.length; i++) resized[i] = "";
    this.extraParams = resized;
  }

  // Defensive the same way getExtraParams() is - null/out-of-range
  // reads back as 1 (a face's own default - see this field's own
  // declaration comment above and ensurePhaseRatioLength()'s own comment
  // below for why 1, not 0), never throws.
  float getPhaseRatio (int n) {
    if (this.phaseRatio == null || n < 0 || n >= this.phaseRatio.length) return 1;
    return this.phaseRatio[n];
  }

  // Clamped to 0..1 here, at the one write path, rather than trusting
  // every caller (a Spinner already bounds its own input, but a script
  // command or an importer might not) - same spirit as adjustFaceProperties()
  // (edit3D.pde) clamping Material/Layer/etc. to their own valid ranges.
  void setPhaseRatio (int n, float p) {
    this.phaseRatio[n] = constrain(p, 0, 1);
  }

  // ensureExtraParamsLength()'s own counterpart for phaseRatio - see its
  // comment above for why this can legitimately be needed at all (a
  // call site that replaces this.nodes/this.options wholesale without
  // extending every parallel array in lockstep).
  void ensurePhaseRatioLength () {
    if (this.phaseRatio != null && this.phaseRatio.length == this.nodes.length) return;
    float[] resized = new float[this.nodes.length];
    java.util.Arrays.fill(resized, 1); // any newly-added slot defaults to 1, same as create()/createBatch()
    int copyLen = (this.phaseRatio == null) ? 0 : min(this.phaseRatio.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.phaseRatio[i];
    this.phaseRatio = resized;
  }

  // The point getPhaseRatioScaledVertices() below scales every vertex
  // toward/away from - currently the simple average of the face's own
  // vertex coordinates (cheap, and matches the nearby normal-lines debug
  // overlay's own G_x0/G_y0/G_z0 average a bit further down in this
  // file). Kept as its own small, swappable method on purpose: a
  // different notion of "center" (an area-weighted centroid, the first
  // vertex, the lowest vertex, a bounding-box center, ...) is then a
  // one-method change, without touching getPhaseRatioScaledVertices()
  // or any of its callers.
  float[] getFaceCenter (int f) {
    float cx = 0;
    float cy = 0;
    float cz = 0;
    int len = this.nodes[f].length;
    for (int j = 0; j < len; j++) {
      int vNo = this.nodes[f][j];
      cx += allPoints.getX(vNo);
      cy += allPoints.getY(vNo);
      cz += allPoints.getZ(vNo);
    }
    cx /= len;
    cy /= len;
    cz /= len;
    return new float[]{cx, cy, cz};
  }

  // The linear scale factor getPhaseRatioScaledVertices() below applies
  // on all 3 axes - a face's area (for a uniform scale about a fixed
  // point, regardless of which point) is linear in the square of this
  // factor, so a square root of phaseRatio here means half phase ratio
  // gives exactly half the area, as asked for - same reasoning as
  // allSolids' own cube root for volume, one power lower since a face is
  // 2D, not 3D.
  float phaseRatioScaledLinearFactor (int n) {
    return sqrt(this.getPhaseRatio(n));
  }

  // A face's vertices are points shared with other faces (this.nodes[f]
  // is indices into the shared allPoints pool, not this face's own
  // private coordinates - two faces can share an edge's two points), so
  // this never writes back into allPoints - the array returned here is
  // this face's own private copy, built fresh every call. Shared by
  // getPhaseRatioScaledVertices() below (every renderer/exporter's own
  // entry point) and build_win3DCache()'s own SHADE.Face_PhaseRatioOverlay
  // branch, which reads this directly instead - see that branch's own
  // comment for why.
  float[][] getRawVertices (int f) {
    int len = this.nodes[f].length;
    float[][] verts = new float [len][3];
    for (int j = 0; j < len; j++) {
      int vNo = this.nodes[f][j];
      verts[j][0] = allPoints.getX(vNo);
      verts[j][1] = allPoints.getY(vNo);
      verts[j][2] = allPoints.getZ(vNo);
    }
    return verts;
  }

  // The one place a face's actual vertex coordinates should be read from
  // for rendering or export - this.draw() (WIN3D/OBJ3D/HTML/RAD3D) and
  // every export*.pde file that emits face geometry (DXF, CityGML,
  // GeoJSON, KML, IFC, Shapefile, PLY, TopoJSON, STL) all call this
  // instead of indexing allPoints via this.nodes[f] directly, so every
  // one of them renders/exports the exact same phase-ratio-scaled
  // polygon - nothing shows one shrunk face differently from another.
  // The one deliberate exception is build_win3DCache()'s own
  // SHADE.Face_PhaseRatioOverlay branch (an interactive-viewport-only
  // shading mode, never consulted by any exporter), which calls
  // getRawVertices() above directly instead, so that mode alone can show
  // the original, un-shrunk polygon while every other mode and every
  // export keeps showing the true as-built (phase-ratio-scaled) one.
  //
  // Early-returns the raw, unscaled vertex array at phaseRatio 1 (the
  // overwhelmingly common case - most faces are already "complete")
  // before computing a center at all, so a fully-built scene pays
  // nothing beyond the same allPoints reads every caller already did
  // before this method existed. Only an actually-incomplete face
  // (phaseRatio < 1) pays for getFaceCenter()'s own extra pass and the
  // scaling loop below.
  float[][] getPhaseRatioScaledVertices (int f) {
    float[][] verts = this.getRawVertices(f);

    if (this.getPhaseRatio(f) == 1) return verts;

    float[] center = this.getFaceCenter(f);
    float factor = this.phaseRatioScaledLinearFactor(f);

    int len = verts.length;
    for (int j = 0; j < len; j++) {
      verts[j][0] = center[0] + (verts[j][0] - center[0]) * factor;
      verts[j][1] = center[1] + (verts[j][1] - center[1]) * factor;
      verts[j][2] = center[2] + (verts[j][2] - center[2]) * factor;
    }

    return verts;
  }

  // Convenience wrappers around extraParamsHelpers.pde's own shared
  // parse/stringify - see its own comment for what "never null, never
  // throws" and "collapses back to """ actually mean here. Nothing else
  // in this file should call JSONObject.parse()/extraParamsFromJSONObject()
  // directly - this is the one place that does, same as getMaterial()/
  // setMaterial() are the one place that reaches into options[n][0].
  JSONObject getExtraParamsObject (int n) {
    return extraParamsToJSONObject(this.getExtraParams(n));
  }

  void setExtraParamsObject (int n, JSONObject obj) {
    this.setExtraParams(n, extraParamsFromJSONObject(obj));
  }

  // Resets every face's own extraParams back to "" (its documented
  // default, above) regardless of selection - the "Strip ExtraParams
  // Scene" action's (actions.pde) own per-category counterpart to
  // "Strip ExtraParams Selection", which instead only reaches whatever
  // Select3D.faceSelection currently holds (extraParamsSelection.pde).
  // ensureExtraParamsLength() first so this reaches every face that
  // currently exists, even one extraParams was never resized to cover.
  void stripAllExtraParams () {
    this.ensureExtraParamsLength();
    for (int n = 0; n < this.extraParams.length; n++) this.extraParams[n] = "";
  }


  void beginNewFace () {

    int[] newFace_nodes = {};

    this.create(newFace_nodes);

  }

  void add_VertexToLastFace (float x, float y, float z) {

    int n = this.nodes.length - 1;

    int[] newVertex = {
      allPoints.create(x, y, z)
    };

    this.nodes[n] = (int[]) concat(this.nodes[n], newVertex);

  }




  int create (int[] f) {

    int[][] newFace_options = {
      {
        current_Material, current_Tessellation, current_Layer, current_Visibility, current_Weight, current_Closed
      }
    };

    this.options =  (int[][]) concat(this.options, newFace_options);

    int[][] newFace_nodes = {
      f
    };

    this.nodes = (int[][]) concat(this.nodes, newFace_nodes);

    // Reads the same ambient-global current_ExtraParams used above for
    // current_Material/etc. (globalVariables.pde's own comment) - "" by
    // default (this field's own "nothing here" value), or whatever a
    // caller (an add_*_Core primitive builder, an importXxx.pde file)
    // set it to immediately before this call.
    this.extraParams = (String[]) concat(this.extraParams, new String[]{ current_ExtraParams });

    // Reads the same ambient-global current_PhaseRatio used above for
    // current_ExtraParams (globalVariables.pde's own comment) - 1
    // (complete, this field's own default) unless a caller (a GIS/DXF
    // importer restoring a "phaseRatio" property/attribute it found - see
    // current_PhaseRatio's own comment) set it to something else
    // immediately before this call. See getPhaseRatio()'s own comment for
    // why 1, not 0, is this field's own default.
    this.phaseRatio = (float[]) concat(this.phaseRatio, new float[]{ current_PhaseRatio });

    if (allGroups.num > 0) allGroups.Faces[allGroups.num - 1][1] = this.nodes.length - 1;

    return(this.nodes.length - 1);
  }

  // Same result as calling create() once per row of newFacesNodes, in
  // order (including the SAME current_Material/Tessellation/Layer/
  // Visibility/Weight/Closed snapshot taken for every one of them, and
  // the same allGroups.Faces[...][1] update at the end, just computed
  // once against the batch's own final this.nodes.length instead of
  // once per face) - but with a single concat() each for this.options/
  // this.nodes for the WHOLE batch, instead of one pair of concat()
  // calls per face - see Points.createBatch()'s own comment (points.
  // pde) for why that difference matters: importLas.pde's own box-grid
  // meshing (lasCreateBoxGridFaces()) creates many thousands of faces
  // in one pass, and concat()-per-face costs roughly the SQUARE of the
  // final face count there, not something close to linear in it.
  // Returns each new face's own real index, in the same order as
  // newFacesNodes, the same way a loop of plain create() calls would
  // have.
  int[] createBatch (int[][] newFacesNodes) {
    int n = newFacesNodes.length;

    int[][] newOptions = new int[n][6];
    for (int i = 0; i < n; i++) {
      newOptions[i] = new int[]{ current_Material, current_Tessellation, current_Layer, current_Visibility, current_Weight, current_Closed };
    }
    this.options = (int[][]) concat(this.options, newOptions);

    this.nodes = (int[][]) concat(this.nodes, newFacesNodes);

    // Same ambient current_ExtraParams snapshot as create() above,
    // applied uniformly across the whole batch (mirroring the single
    // current_Material/etc. snapshot already taken for newOptions above) -
    // "" by default, or whatever a caller set it to immediately before
    // this call.
    String[] newExtraParams = new String[n];
    java.util.Arrays.fill(newExtraParams, current_ExtraParams);
    this.extraParams = (String[]) concat(this.extraParams, newExtraParams);

    // Same ambient current_PhaseRatio snapshot as create() above, applied
    // uniformly across the whole batch (mirroring the single current_
    // ExtraParams snapshot already taken for newExtraParams above).
    float[] newPhaseRatio = new float[n];
    java.util.Arrays.fill(newPhaseRatio, current_PhaseRatio);
    this.phaseRatio = (float[]) concat(this.phaseRatio, newPhaseRatio);

    if (allGroups.num > 0) allGroups.Faces[allGroups.num - 1][1] = this.nodes.length - 1;

    int[] indices = new int[n];
    int startIndex = this.nodes.length - n;
    for (int i = 0; i < n; i++) indices[i] = startIndex + i;
    return indices;
  }










  void draw (int target_window) {

    if (this.displayAll) {

      if (target_window == TypeWindow.WIN3D) {

        if (this.showNormalLines) {

          for (int f = 0; f < this.nodes.length; f++) {

            int vsb = this.getVisibility(f);

            if (vsb > 0) {

              // Same SHADE.Face_PhaseRatioOverlay exception as
              // build_win3DCache()'s own base_Vertices line (its own
              // comment) - keeps this normal-line overlay lined up with
              // whichever polygon (shrunk or original) that mode is
              // actually drawing, rather than always the shrunk one.
              float[][] base_Vertices = (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay) ? this.getRawVertices(f) : this.getPhaseRatioScaledVertices(f);

              float G_x0 = 0;
              float G_y0 = 0;
              float G_z0 = 0;

              float G_x1 = 0;
              float G_y1 = 0;
              float G_z1 = 0;

              float n = float(base_Vertices.length);

              for (int s = 0; s < base_Vertices.length; s++) {

                int s_next = (s + 1) % base_Vertices.length;
                int s_prev = (s + base_Vertices.length - 1) % base_Vertices.length;

                PVector U = new PVector(base_Vertices[s_next][0] - base_Vertices[s][0], base_Vertices[s_next][1] - base_Vertices[s][1], base_Vertices[s_next][2] - base_Vertices[s][2]);
                PVector V = new PVector(base_Vertices[s_prev][0] - base_Vertices[s][0], base_Vertices[s_prev][1] - base_Vertices[s][1], base_Vertices[s_prev][2] - base_Vertices[s][2]);
                PVector UV = U.cross(V);
                float[] W = {
                  UV.x, UV.y, UV.z
                };
                W = funcs.vec3_unit(W);

                float x0 = base_Vertices[s][0] * overallScale * WIN3D.scale;
                float y0 = base_Vertices[s][1] * overallScale * WIN3D.scale;
                float z0 = base_Vertices[s][2] * overallScale * WIN3D.scale;

                float x1 = (base_Vertices[s][0] + W[0]) * overallScale * WIN3D.scale;
                float y1 = (base_Vertices[s][1] + W[1]) * overallScale * WIN3D.scale;
                float z1 = (base_Vertices[s][2] + W[2]) * overallScale * WIN3D.scale;

                G_x0 += x0 / n;
                G_y0 += y0 / n;
                G_z0 += z0 / n;

                G_x1 += x1 / n;
                G_y1 += y1 / n;
                G_z1 += z1 / n;
              }

              WIN3D.graphics.strokeWeight(3);
              WIN3D.graphics.stroke(127, 255, 127);
              WIN3D.graphics.line(G_x0, -G_y0, G_z0, G_x1, -G_y1, G_z1);

              WIN3D.graphics.strokeWeight(1);
              WIN3D.graphics.stroke(0, 127, 0);

              for (int s = 0; s < base_Vertices.length; s++) {

                float x0 = base_Vertices[s][0] * overallScale * WIN3D.scale;
                float y0 = base_Vertices[s][1] * overallScale * WIN3D.scale;
                float z0 = base_Vertices[s][2] * overallScale * WIN3D.scale;

                WIN3D.graphics.line(x0, -y0, z0, G_x1, -G_y1, G_z1);
              }
            }
          }
        }

        // Camera-only frames (orbit/pan/zoom/roll) reach this point with
        // win3DCache_isValid() == true: replay the cached GPU buffers under
        // whatever transform put_3DViewport() already pushed, instead of
        // re-tessellating + re-coloring every face again.
        if (!this.win3DCache_isValid()) {
          this.win3DCache = this.build_win3DCache();
          this.win3DCache_recordState();
        }

        WIN3D.graphics.shape(this.win3DCache);

        if (this.displayEdges && this.win3DCache_edgePolygons != null) {
          WIN3D.graphics.stroke(0, 0, 0);
          WIN3D.graphics.strokeWeight(1);
          WIN3D.graphics.noFill();
          WIN3D.graphics.beginShape(LINES);

          int len = this.win3DCache_edgePolygons.size();
          for (int p = 0; p < len; p++) {
            float[][] poly = this.win3DCache_edgePolygons.get(p);
            int n = poly.length;

            for (int s = 0; s < n; s++) {
              int s_next = (s + 1) % n;

              // obj inputs break rectangles to triangles
              // and we don't want to see the diagonal lines
              // so skip non orthogonal edges of triangles here
              if(n == 3 &&
                poly[s][0] != poly[s_next][0] &&
                poly[s][1] != poly[s_next][1] &&
                poly[s][2] != poly[s_next][2]
              ) break;

              WIN3D.graphics.vertex(poly[s][0], poly[s][1], poly[s][2]);
              WIN3D.graphics.vertex(poly[s_next][0], poly[s_next][1], poly[s_next][2]);
            }
          }

          WIN3D.graphics.endShape();
        }
      }

      if (target_window == TypeWindow.OBJ3D) {

        int Create_Face_Texture = 0;

        if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
            (WIN3D.shadingMode == SHADE.Vertex_Solar) ||
            (WIN3D.shadingMode == SHADE.Vertex_Solid) ||
            (WIN3D.shadingMode == SHADE.Vertex_Elevation)) {
          Create_Face_Texture = 1;
        }

        if (Create_Face_Texture == 0) {

          if (User3D.exporterMaterialLibrary) {

            int[] used_Materials = new int [allMaterials.Number];

            for (int i = 0; i < used_Materials.length; i++) {
              used_Materials[i] = 0;
            }

            for (int f = 0; f < this.nodes.length; f++) {

              int mt = this.getMaterial(f);

              used_Materials[mt] += 1;
            }

            for (int mt = 0; mt < allMaterials.Number; mt++) {

              if (used_Materials[mt] != 0) {

                float a = allMaterials.Color[mt][0] / 255.0;
                float r = allMaterials.Color[mt][1] / 255.0;
                float g = allMaterials.Color[mt][2] / 255.0;
                float b = allMaterials.Color[mt][3] / 255.0;

                mtlOutput.println("newmtl SurfaceMaterial" + nf(mt, 0));
                mtlOutput.println("\tilum 2"); // 0:Color on and Ambient off, 1:Color on and Ambient on, 2:Highlight on, etc.
                mtlOutput.println("\tKa " + nf(r, 0, 3) + " " + nf(g, 0, 3) + " " + nf(b, 0, 3)); // ambient
                mtlOutput.println("\tKd " + nf(r, 0, 3) + " " + nf(g, 0, 3) + " " + nf(b, 0, 3)); // diffuse
                mtlOutput.println("\tKs 0.000 0.000 0.000"); // specular
                mtlOutput.println("\tNs 10.00"); // 0-1000 specular exponent
                mtlOutput.println("\tNi 1.500"); // 0.001-10 (glass:1.5) optical_density (index of refraction)

                mtlOutput.println("\td " + nf(a, 0, 3)); //  0-1 transparency  d = Tr, or maybe d = 1 - Tr
                mtlOutput.println("\tTr " + nf(a, 0, 3)); //  0-1 transparency
                mtlOutput.println("\tTf 1.000 1.000 1.000"); //  transmission filter
              }
            }
          }


          for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {

            if (allGroups.getStart_Face(OBJ_ID) <= allGroups.getStop_Face(OBJ_ID)) {

              for (int back_or_front = 1 - int(User3D.exporterDoubleSided); back_or_front <= 1; back_or_front++) {

                num_vertices_added = 0;

                for (int _turn = 1; _turn < 4; _turn++) {

                  if (_turn == 3) {
                    if (User3D.exporterMaintainPolygons == 1) {
                      obj_lastGroupNumber += 1;
                      objOutput.println("g Object3D_" + nf(OBJ_ID, 0) + "_side" + nf(back_or_front, 0));
                    }
                  }

                  int prev_mt = -1;

                  // "&& (f < this.nodes.length)" added here (and at this
                  // same loop's other two occurrences below, for the
                  // WIN3D and HTML render targets) - a group's own
                  // stored start/stop can go stale relative to the live
                  // array (e.g. undo restoring an older, smaller state),
                  // the same way a selection can; see
                  // select3D.pde's get_Face_Vertices() for the fuller
                  // reasoning.
                  for (int f = allGroups.getStart_Face(OBJ_ID); (f <= allGroups.getStop_Face(OBJ_ID)) && (f < this.nodes.length); f++) {

                    if (_turn == 3) {
                      if (User3D.exporterMaterialLibrary) {
                        int mt = this.getMaterial(f);
                        if (prev_mt != mt) {
                          objOutput.println("usemtl SurfaceMaterial" + nf(mt, 0));
                          prev_mt = mt;
                        }
                      }
                    }

                    int tessellation = this.getTessellation(f);

                    int totalNumberOfSubs = 1;
                    if (this.getMaterial(f) == 0) {
                      tessellation += this.displayTessellation;
                    }

                    if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

                    float[][] base_Vertices = this.getPhaseRatioScaledVertices(f);

                    for (int n = 0; n < totalNumberOfSubs; n++) {

                      float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);

                      for (int s = 0; s < subFace.length; s++) {

                        if (_turn == 1) {
                          OBJprintVertex(subFace[s][0], subFace[s][1], subFace[s][2]);
                        }

                        if (_turn == 2) {

                          float t = PI / float(subFace.length);

                          float u = 0.5 * cos((2 * s + 1) * t) / cos(t) + 0.5;
                          float v = 0.5 * sin((2 * s + 1) * t) / cos(t) + 0.5;

                          OBJprintVtexture(u, v, 0);
                        }
                      }


                      if (_turn == 3) {

                        num_vertices_added += subFace.length;

                        if (User3D.exporterMaintainPolygons == 0) {
                          obj_lastGroupNumber += 1;
                          objOutput.println("g Object3D_" + nf(OBJ_ID, 0) + "_side" + nf(back_or_front, 0) + "_face" + nf(f, 0) + "_sub" + nf(n, 0));
                        }

                        obj_lastFaceNumber += 1;

                        objOutput.print("f ");
                        if (back_or_front == 1) {
                          for (int s = 0; s < subFace.length; s++) {
                            String n_txt = nf(obj_lastVertexNumber + num_vertices_added - s, 0);
                            String m_txt = nf(obj_lastVtextureNumber + num_vertices_added - s, 0);
                            objOutput.print(n_txt + "/" + m_txt);
                            if (s < subFace.length - 1) {
                              objOutput.print(" ");
                            }
                          }
                        } else {
                          for (int s = subFace.length - 1; s >= 0; s--) {
                            String n_txt = nf(obj_lastVertexNumber + num_vertices_added - s, 0);
                            String m_txt = nf(obj_lastVtextureNumber + num_vertices_added - s, 0);
                            objOutput.print(n_txt + "/" + m_txt);
                            if (s > 0) {
                              objOutput.print(" ");
                            }
                          }
                        }
                        objOutput.println("");
                      }
                    }
                  }
                }

                obj_lastVertexNumber += num_vertices_added;
                obj_lastVtextureNumber += num_vertices_added;
              }
            }
          }
        } else {

          int PAL_type = SHADE.get_PAL_type();
          int PAL_direction = SHADE.get_PAL_direction();
          float PAL_multiplier = SHADE.get_PAL_multiplier();

          String the_filename = "";
          String TEXTURE_path = "";

          if (User3D.exporterMaterialLibrary) {

            the_filename = "shadePalette.bmp";

            TEXTURE_path = Folder_Export3D + "/" + Subfolder_exportMaps + the_filename;

            println("Saving texture:", TEXTURE_path);

            int resX = User3D.exporterColorScaleResolution;
            int resY = User3D.exporterColorScaleResolution / 16;

            PImage palette_Texture = createImage(resX, resY, ARGB);


            palette_Texture.loadPixels();

            for (int np = 0; np < (resX * resY); np++) {
              int Image_X = np % resX;
              int Image_Y = np / resX;

              float _val = (Image_X / (0.5 * resX)) - 1;

              float _u = 0.5 + _val;

              if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
                  (WIN3D.shadingMode == SHADE.Vertex_Solar)) {
                if (WIN3D.impactTypeIndex == Impact_ACTIVE) _u = 0.5 + 0.5 * _val;
              }

              float[] COL = PAINT.getColorStyle(PAL_type, _u);

              palette_Texture.pixels[np] = color(COL[1], COL[2], COL[3], COL[0]);
            }

            palette_Texture.updatePixels();

            palette_Texture.save(TEXTURE_path);



            mtlOutput.println("newmtl " + the_filename.replace('.', '_'));
            mtlOutput.println("\tilum 2"); // 0:Color on and Ambient off, 1:Color on and Ambient on, 2:Highlight on, etc.
            mtlOutput.println("\tKa 1.000 1.000 1.000"); // ambient
            mtlOutput.println("\tKd 1.000 1.000 1.000"); // diffuse
            mtlOutput.println("\tKs 0.000 0.000 0.000"); // specular
            mtlOutput.println("\tNs 10.00"); // 0-1000 specular exponent
            mtlOutput.println("\tNi 1.500"); // 0.001-10 (glass:1.5) optical_density (index of refraction)

            mtlOutput.println("\td 1.000"); //  0-1 transparency  d = Tr, or maybe d = 1 - Tr
            mtlOutput.println("\tTr 1.000"); //  0-1 transparency
            mtlOutput.println("\tTf 1.000 1.000 1.000"); //  transmission filter

            //mtlOutput.println("\tmap_Ka " + Subfolder_exportMaps + the_filename); // ambient map
            mtlOutput.println("\tmap_Kd " + Subfolder_exportMaps + the_filename); // diffuse map

          }


          for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {

            if (allGroups.getStart_Face(OBJ_ID) <= allGroups.getStop_Face(OBJ_ID)) {

              for (int back_or_front = 1 - int(User3D.exporterDoubleSided); back_or_front <= 1; back_or_front++) {

                num_vertices_added = 0;

                for (int _turn = 1; _turn < 4; _turn++) {

                  int CurrentFaceTextureNumber = -1;

                  if (_turn == 3) {

                    if (User3D.exporterMaintainPolygons == 1) {
                      obj_lastGroupNumber += 1;
                      objOutput.println("g Object3D_" + nf(OBJ_ID, 0) + "_side" + nf(back_or_front, 0));
                    }

                    if (User3D.exporterMaterialLibrary) {

                      objOutput.println("usemtl " +  the_filename.replace('.', '_'));

                    }
                  }

                  for (int f = allGroups.getStart_Face(OBJ_ID); (f <= allGroups.getStop_Face(OBJ_ID)) && (f < this.nodes.length); f++) {

                    int tessellation = this.getTessellation(f);

                    int totalNumberOfSubs = 1;
                    if (this.getMaterial(f) == 0) {
                      tessellation += this.displayTessellation;
                    }

                    if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

                    float x1 = 0;
                    float y1 = 0;
                    float z1 = 0;

                    float x2 = 0;
                    float y2 = 0;
                    float z2 = 0;

                    float x3 = 0;
                    float y3 = 0;
                    float z3 = 0;

                    float x4 = 0;
                    float y4 = 0;
                    float z4 = 0;

                    float[][] base_Vertices = this.getPhaseRatioScaledVertices(f);

                    for (int n = 0; n < totalNumberOfSubs; n++) {

                      float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);

                      CurrentFaceTextureNumber += 1;

                      if (_turn == 1) {

                        if (User3D.exporterMaterialLibrary) {

                          for (int s = 0; s < subFace.length; s++) {

                            float[] COL = {
                              255, 255, 255, 255
                            };

                            if (s == 0) {
                              x1 = subFace[s][0];
                              y1 = subFace[s][1];
                              z1 = subFace[s][2];
                            }
                            if (s == 1) {
                              x2 = subFace[s][0];
                              y2 = subFace[s][1];
                              z2 = subFace[s][2];
                            }
                            if (s == 2) {
                              x3 = subFace[s][0];
                              y3 = subFace[s][1];
                              z3 = subFace[s][2];
                            }
                            if (s == 3) {
                              x4 = subFace[s][0];
                              y4 = subFace[s][1];
                              z4 = subFace[s][2];
                            }
                          }

                        }

                        OBJprintVertex(x1, y1, z1);
                        OBJprintVertex(x2, y2, z2);
                        OBJprintVertex(x3, y3, z3);
                        OBJprintVertex(x4, y4, z4);
                      }

                      if (_turn == 2) {

                        for (int s = 0; s < subFace.length; s++) {

                          float _u = 0;

                          int s_next = (s + 1) % subFace.length;
                          int s_prev = (s + subFace.length - 1) % subFace.length;

                          if (WIN3D.shadingMode == SHADE.Global_Solar) {

                            if (back_or_front == 0) {
                              int s_temp = s_next;
                              s_next = s_prev;
                              s_prev = s_temp;
                            }

                            _u = SHADE.vertexU_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
                          }

                          if (WIN3D.shadingMode == SHADE.Vertex_Solar) {

                            _u = SHADE.vertexU_Vertex_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
                          }

                          if (WIN3D.shadingMode == SHADE.Vertex_Solid) {

                            _u = SHADE.vertexU_Vertex_Solid(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
                          }

                          if (WIN3D.shadingMode == SHADE.Vertex_Elevation) {

                            _u = SHADE.vertexU_Vertex_Elevation(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
                          }


                          float u0 = 0.5 * (_u + 0.5);

                          if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
                              (WIN3D.shadingMode == SHADE.Vertex_Solar)) {

                            if (WIN3D.impactTypeIndex == Impact_ACTIVE) {
                              u0 = _u;
                            }
                          }

                          if (u0 > 1) u0 = 1;
                          if (u0 < 0) u0 = 0;

                          OBJprintVtexture(u0, 0.5, 0);
                        }


                      }

                      if (_turn == 3) {

                        num_vertices_added += 4;

                        if (User3D.exporterMaintainPolygons == 0) {
                          obj_lastGroupNumber += 1;
                          objOutput.println("g Object3D_" + nf(OBJ_ID, 0) + "_side" + nf(back_or_front, 0) + "_face" + nf(f, 0) + "_sub" + nf(n, 0));
                        }

                        String n1_txt = nf(obj_lastVertexNumber + num_vertices_added - 3, 0);
                        String n2_txt = nf(obj_lastVertexNumber + num_vertices_added - 2, 0);
                        String n3_txt = nf(obj_lastVertexNumber + num_vertices_added - 1, 0);
                        String n4_txt = nf(obj_lastVertexNumber + num_vertices_added - 0, 0);

                        String m1_txt = nf(obj_lastVtextureNumber + num_vertices_added - 3, 0);
                        String m2_txt = nf(obj_lastVtextureNumber + num_vertices_added - 2, 0);
                        String m3_txt = nf(obj_lastVtextureNumber + num_vertices_added - 1, 0);
                        String m4_txt = nf(obj_lastVtextureNumber + num_vertices_added - 0, 0);

                        obj_lastFaceNumber += 1;
                        if (back_or_front == 1) {
                          objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n2_txt + "/" + m2_txt + " " + n3_txt + "/" + m3_txt + " " + n4_txt + "/" + m4_txt);
                        } else {
                          objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n4_txt + "/" + m4_txt + " " + n3_txt + "/" + m3_txt + " " + n2_txt + "/" + m2_txt);
                        }
                      }
                    }
                  }
                }

                obj_lastVertexNumber += num_vertices_added;
                obj_lastVtextureNumber += num_vertices_added;
              }
            }
          }
        }
      }

      if (target_window == TypeWindow.HTML) {

        int Create_Face_Texture = 0;

        if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
            (WIN3D.shadingMode == SHADE.Vertex_Solar) ||
            (WIN3D.shadingMode == SHADE.Vertex_Solid) ||
            (WIN3D.shadingMode == SHADE.Vertex_Elevation)) {

          Create_Face_Texture = 1;
        }

        int PAL_type = SHADE.get_PAL_type();
        int PAL_direction = SHADE.get_PAL_direction();
        float PAL_multiplier = SHADE.get_PAL_multiplier();

        String the_filename = "";
        String TEXTURE_path = "";

        if (User3D.exporterMaterialLibrary) {

          if (Create_Face_Texture == 0) {

            int[] used_Materials = new int [allMaterials.Number];

            for (int i = 0; i < used_Materials.length; i++) {
              used_Materials[i] = 0;
            }

            for (int f = 0; f < this.nodes.length; f++) {

              int mt = this.getMaterial(f);

              used_Materials[mt] += 1;
            }

            for (int mt = 0; mt < allMaterials.Number; mt++) {

              if (used_Materials[mt] != 0) {

                htmlOutput.println("\t\t\t\t<Appearance DEF='SurfaceMaterial" + nf(mt, 0) + "'>");
                htmlOutput.print  ("\t\t\t\t\t<Material");
                htmlOutput.print  (" transparency='" + nf(1 - allMaterials.Color[mt][0] / 255.0, 0, 3) + "'");
                htmlOutput.print  (" diffuseColor='" + nf(allMaterials.Color[mt][1] / 255.0, 0, 3) + " " +
                                                       nf(allMaterials.Color[mt][2] / 255.0, 0, 3) + " " +
                                                       nf(allMaterials.Color[mt][3] / 255.0, 0, 3) + "'");
                htmlOutput.println("></Material>");
                htmlOutput.println("\t\t\t\t</Appearance>");

              }
            }

          } else {

            the_filename = "shadePalette.bmp";

            TEXTURE_path = Folder_Export3D + "/" + Subfolder_exportMaps + the_filename;

            htmlOutput.println("\t\t\t\t<Appearance DEF='" + the_filename + "'>");
            htmlOutput.println("\t\t\t\t\t<ImageTexture url='"+ Subfolder_exportMaps + the_filename + "'><ImageTexture/>");
            htmlOutput.println("\t\t\t\t</Appearance>");

            println("Saving texture:", TEXTURE_path);

            int resX = User3D.exporterColorScaleResolution;
            int resY = User3D.exporterColorScaleResolution / 16;

            PImage palette_Texture = createImage(resX, resY, ARGB);

            palette_Texture.loadPixels();

            for (int np = 0; np < (resX * resY); np++) {
              int Image_X = np % resX;
              int Image_Y = np / resX;

              float _val = (Image_X / (0.5 * resX)) - 1;

              float _u = 0.5 + _val;

              if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
                  (WIN3D.shadingMode == SHADE.Vertex_Solar)) {

                if (WIN3D.impactTypeIndex == Impact_ACTIVE) _u = 0.5 + 0.5 * _val;
              }

              float[] COL = PAINT.getColorStyle(PAL_type, _u);

              palette_Texture.pixels[np] = color(COL[1], COL[2], COL[3], COL[0]);
            }

            palette_Texture.updatePixels();

            palette_Texture.save(TEXTURE_path);

          }
        }


        for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {

          if (allGroups.getStart_Face(OBJ_ID) <= allGroups.getStop_Face(OBJ_ID)) {

            htmlOutput.println("\t\t\t\t<group>");

            for (int f = allGroups.getStart_Face(OBJ_ID); (f <= allGroups.getStop_Face(OBJ_ID)) && (f < this.nodes.length); f++) {

              if (this.nodes[f].length > 2) {

                int mt = this.getMaterial(f);

                int tessellation = this.getTessellation(f);

                int totalNumberOfSubs = 1;
                if (this.getMaterial(f) == 0) {
                  tessellation += this.displayTessellation;
                }

                if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

                float[][] base_Vertices = this.getPhaseRatioScaledVertices(f);

                for (int n = 0; n < totalNumberOfSubs; n++) {

                  float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);

                  for (int back_or_front = 1 - int(User3D.exporterDoubleSided); back_or_front <= 1; back_or_front++) {

                    htmlOutput.println("\t\t\t\t\t<shape>");

                    if (Create_Face_Texture == 0) {
                      htmlOutput.println("\t\t\t\t\t\t<Appearance USE='SurfaceMaterial" + nf(mt, 0) + "'></Appearance>");
                    }
                    else {
                      htmlOutput.println("\t\t\t\t\t\t<Appearance USE='" + the_filename + "'></Appearance>");
                    }


                    htmlOutput.print  ("\t\t\t\t\t\t<IndexedFaceSet");

                    htmlOutput.print  (" coordIndex='");
                    for (int q = 0; q < subFace.length; q++) {
                      if (q > 0) {
                        htmlOutput.print(" ");
                      }
                      htmlOutput.print(nf(q, 0));
                    }
                    htmlOutput.println(" -1'>");

                    htmlOutput.print  ("\t\t\t\t\t\t\t<Coordinate point='");
                    for (int q = 0; q < subFace.length; q++) {
                      if (q > 0) {
                        htmlOutput.print(",");
                      }
                      int s = q;
                      if (back_or_front == 0) {
                        s = subFace.length - 1 - q;
                      }

                      htmlOutput.print(nf(subFace[s][0], 0, User3D.exporterPrecisionVertex) + " " +
                                       nf(subFace[s][1], 0, User3D.exporterPrecisionVertex) + " " +
                                       nf(subFace[s][2], 0, User3D.exporterPrecisionVertex));
                    }
                    htmlOutput.println("'></Coordinate>");






                    if (Create_Face_Texture == 1) {

                      htmlOutput.print  ("\t\t\t\t\t\t\t<TextureCoordinate point='");
                      for (int q = 0; q < subFace.length; q++) {
                        if (q > 0) {
                          htmlOutput.print(",");
                        }
                        int s = q;
                        if (back_or_front == 0) {
                          s = subFace.length - 1 - q;
                        }

                        float _u = 0;

                        int s_next = (s + 1) % subFace.length;
                        int s_prev = (s + subFace.length - 1) % subFace.length;

                        if (WIN3D.shadingMode == SHADE.Global_Solar) {

                          if (back_or_front == 0) {
                            int s_temp = s_next;
                            s_next = s_prev;
                            s_prev = s_temp;
                          }

                          _u = SHADE.vertexU_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
                        }

                        if (WIN3D.shadingMode == SHADE.Vertex_Solar) {

                          _u = SHADE.vertexU_Vertex_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
                        }

                        if (WIN3D.shadingMode == SHADE.Vertex_Solid) {

                          _u = SHADE.vertexU_Vertex_Solid(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
                        }

                        if (WIN3D.shadingMode == SHADE.Vertex_Elevation) {

                          _u = SHADE.vertexU_Vertex_Elevation(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
                        }


                        float u0 = 0.5 * (_u + 0.5);

                        if ((WIN3D.shadingMode == SHADE.Global_Solar) ||
                            (WIN3D.shadingMode == SHADE.Vertex_Solar)) {

                          if (WIN3D.impactTypeIndex == Impact_ACTIVE) {
                            u0 = _u;
                          }
                        }

                        if (u0 > 1) u0 = 1;
                        if (u0 < 0) u0 = 0;

                        HTMLprintVtexture(u0, 0.5);
                      }

                      htmlOutput.println("'></TextureCoordinate>");
                    }


                    htmlOutput.println("\t\t\t\t\t\t</IndexedFaceSet>");

                    htmlOutput.println("\t\t\t\t\t</shape>");

                  }
                }
              }
            }
            htmlOutput.println("\t\t\t\t</group>");
          }
        }
      }


      if (target_window == TypeWindow.RAD3D) {

        int[] used_Materials = new int [allMaterials.Number];

        for (int i = 0; i < used_Materials.length; i++) {
          used_Materials[i] = 0;
        }

        for (int f = 0; f < this.nodes.length; f++) {

          int mt = this.getMaterial(f);

          used_Materials[mt] += 1;
        }

        for (int mt = 0; mt < allMaterials.Number; mt++) {

          if (used_Materials[mt] != 0) {

            float a = allMaterials.Color[mt][0] / 255.0;
            float r = allMaterials.Color[mt][1] / 255.0;
            float g = allMaterials.Color[mt][2] / 255.0;
            float b = allMaterials.Color[mt][3] / 255.0;

            radOutput.println("void plastic " + "SurfaceMaterial" + nf(mt, 0));
            radOutput.println("0");
            radOutput.println("0");
            radOutput.println("5 " + nf(r, 0, User3D.exporterPrecisionVertexTexture) + " " +
                                     nf(g, 0, User3D.exporterPrecisionVertexTexture) + " " +
                                     nf(b, 0, User3D.exporterPrecisionVertexTexture) + " 0 0");

          }
        }

        for (int f = 0; f < this.nodes.length; f++) {

          if (this.nodes[f].length > 2) {

            int mt = this.getMaterial(f);

            int tessellation = this.getTessellation(f);

            int totalNumberOfSubs = 1;
            if (this.getMaterial(f) == 0) {
              tessellation += this.displayTessellation;
            }

            if ((this.nodes[f].length > 4) && (tessellation == 0)) { // don't need it for triangles
              tessellation = 1; // <<<<<<<<<< to enforce all polygons having four vertices during baking process
            }

            if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

            float[][] base_Vertices = this.getPhaseRatioScaledVertices(f);

            for (int n = 0; n < totalNumberOfSubs; n++) {

              float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);

              for (int back_or_front = 1 - int(User3D.exporterDoubleSided); back_or_front <= 1; back_or_front++) {

                if (back_or_front == 1) {

                  radOutput.println("SurfaceMaterial" + nf(mt, 0) + " polygon " + "FACE");
                  radOutput.println("0");
                  radOutput.println("0");
                  radOutput.println("9");

                  radOutput.println(" " + nf(subFace[0][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[0][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[0][2], 0, User3D.exporterPrecisionVertex));
                  radOutput.println(" " + nf(subFace[1][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[1][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[1][2], 0, User3D.exporterPrecisionVertex));
                  radOutput.println(" " + nf(subFace[2][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[2][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[2][2], 0, User3D.exporterPrecisionVertex));

                  if (subFace.length == 4) {

                    radOutput.println("SurfaceMaterial" + nf(mt, 0) + " polygon " + "FACE");
                    radOutput.println("0");
                    radOutput.println("0");
                    radOutput.println("9");

                    radOutput.println(" " + nf(subFace[2][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[2][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[2][2], 0, User3D.exporterPrecisionVertex));
                    radOutput.println(" " + nf(subFace[3][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[3][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[3][2], 0, User3D.exporterPrecisionVertex));
                    radOutput.println(" " + nf(subFace[0][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[0][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[0][2], 0, User3D.exporterPrecisionVertex));
                  }


                } else {

                  radOutput.println("SurfaceMaterial" + nf(mt, 0) + " polygon " + "FACE");
                  radOutput.println("0");
                  radOutput.println("0");
                  radOutput.println("9");

                  radOutput.println(" " + nf(subFace[0][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[0][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[0][2], 0, User3D.exporterPrecisionVertex));
                  radOutput.println(" " + nf(subFace[2][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[2][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[2][2], 0, User3D.exporterPrecisionVertex));
                  radOutput.println(" " + nf(subFace[1][0], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[1][1], 0, User3D.exporterPrecisionVertex) + " " +
                                          nf(subFace[1][2], 0, User3D.exporterPrecisionVertex));

                  if (subFace.length == 4) {

                    radOutput.println("SurfaceMaterial" + nf(mt, 0) + " polygon " + "FACE");
                    radOutput.println("0");
                    radOutput.println("0");
                    radOutput.println("9");

                    radOutput.println(" " + nf(subFace[2][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[2][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[2][2], 0, User3D.exporterPrecisionVertex));
                    radOutput.println(" " + nf(subFace[0][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[0][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[0][2], 0, User3D.exporterPrecisionVertex));
                    radOutput.println(" " + nf(subFace[3][0], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[3][1], 0, User3D.exporterPrecisionVertex) + " " +
                                            nf(subFace[3][2], 0, User3D.exporterPrecisionVertex));
                  }
                }
              }
            }

            radOutput.println();
          }
        }
      }
    }
  }


  // --- WIN3D retained-mode cache (see field block near the top) -----------

  boolean win3DCache_isValid () {
    return this.win3DCache != null &&
      this.win3DCache_builtGeneration            == this.winCacheGeneration &&
      this.win3DCache_shadingMode                == WIN3D.shadingMode &&
      this.win3DCache_impactTypeIndex             == WIN3D.impactTypeIndex &&
      this.win3DCache_displayEdges                == this.displayEdges &&
      this.win3DCache_displayTessellation         == this.displayTessellation &&
      this.win3DCache_activeColorScaleIndex       == this.activeColorScaleIndex &&
      this.win3DCache_activeColorScaleDirection   == this.activeColorScaleDirection &&
      this.win3DCache_activeColorScaleFactor      == this.activeColorScaleFactor &&
      this.win3DCache_passiveColorScaleIndex      == this.passiveColorScaleIndex &&
      this.win3DCache_passiveColorScaleDirection  == this.passiveColorScaleDirection &&
      this.win3DCache_passiveColorScaleFactor     == this.passiveColorScaleFactor &&
      this.win3DCache_areaColorScaleIndex         == this.areaColorScaleIndex &&
      this.win3DCache_areaColorScaleDirection     == this.areaColorScaleDirection &&
      this.win3DCache_areaColorScaleFactor        == this.areaColorScaleFactor &&
      this.win3DCache_phaseRatioColorScaleIndex     == this.phaseRatioColorScaleIndex &&
      this.win3DCache_phaseRatioColorScaleDirection == this.phaseRatioColorScaleDirection &&
      this.win3DCache_phaseRatioColorScaleFactor    == this.phaseRatioColorScaleFactor &&
      this.win3DCache_impactDisplayDay            == impactDisplayDay;
  }

  void win3DCache_recordState () {
    this.win3DCache_builtGeneration           = this.winCacheGeneration;
    this.win3DCache_shadingMode               = WIN3D.shadingMode;
    this.win3DCache_impactTypeIndex           = WIN3D.impactTypeIndex;
    this.win3DCache_displayEdges              = this.displayEdges;
    this.win3DCache_displayTessellation       = this.displayTessellation;
    this.win3DCache_activeColorScaleIndex     = this.activeColorScaleIndex;
    this.win3DCache_activeColorScaleDirection = this.activeColorScaleDirection;
    this.win3DCache_activeColorScaleFactor    = this.activeColorScaleFactor;
    this.win3DCache_passiveColorScaleIndex     = this.passiveColorScaleIndex;
    this.win3DCache_passiveColorScaleDirection = this.passiveColorScaleDirection;
    this.win3DCache_passiveColorScaleFactor    = this.passiveColorScaleFactor;
    this.win3DCache_areaColorScaleIndex        = this.areaColorScaleIndex;
    this.win3DCache_areaColorScaleDirection    = this.areaColorScaleDirection;
    this.win3DCache_areaColorScaleFactor       = this.areaColorScaleFactor;
    this.win3DCache_phaseRatioColorScaleIndex    = this.phaseRatioColorScaleIndex;
    this.win3DCache_phaseRatioColorScaleDirection = this.phaseRatioColorScaleDirection;
    this.win3DCache_phaseRatioColorScaleFactor   = this.phaseRatioColorScaleFactor;
    this.win3DCache_impactDisplayDay           = impactDisplayDay;
  }

  // Straight port of the old immediate-mode WIN3D face-drawing loop - same
  // math, same per-vertex shading calls (SHADE.vertexRender_*) - just
  // recorded into a PShape GROUP instead of issued directly to
  // WIN3D.graphics. Only called from draw() when win3DCache_isValid() is
  // false, i.e. when geometry/material/tessellation/shading actually
  // changed, never on a plain camera move.
  // Caps how many quads/triangles a single chunk shape accumulates before
  // being flushed and replaced by a fresh one - bounds each chunk's own
  // vertex buffer regardless of how large the imported model is, instead
  // of one shape holding every face (a single huge, doubling-reallocated
  // buffer is its own OOM risk, independent of the GLU-tessellation one
  // avoided by using QUADS/TRIANGLES mode in the first place). Still
  // orders-of-magnitude fewer shapes than one per face for any
  // realistically large model.
  final int WIN3D_CACHE_CHUNK_POLYGONS = 10000;

  PShape win3DCache_quadsChunk = null;
  int win3DCache_quadsChunkCount = 0;
  PShape win3DCache_trianglesChunk = null;
  int win3DCache_trianglesChunkCount = 0;

  void resetChunkState () {
    this.win3DCache_quadsChunk = null;
    this.win3DCache_quadsChunkCount = 0;
    this.win3DCache_trianglesChunk = null;
    this.win3DCache_trianglesChunkCount = 0;
  }

  // Flushes (endShape + addChild) whichever chunk is currently open, if
  // any - called once a chunk fills up (to start a fresh one) and once
  // more at the very end of build_win3DCache() to flush whatever's left.
  void flushChunks (PShape group) {
    if (this.win3DCache_quadsChunk != null) {
      this.win3DCache_quadsChunk.endShape();
      group.addChild(this.win3DCache_quadsChunk);
      this.win3DCache_quadsChunk = null;
      this.win3DCache_quadsChunkCount = 0;
    }
    if (this.win3DCache_trianglesChunk != null) {
      this.win3DCache_trianglesChunk.endShape();
      group.addChild(this.win3DCache_trianglesChunk);
      this.win3DCache_trianglesChunk = null;
      this.win3DCache_trianglesChunkCount = 0;
    }
  }

  // Emits one polygon (verts.length vertices, each with its own color -
  // {a,r,g,b} per vertex matching the SHADE.vertexRender_*()/COL
  // convention used throughout this file, or null to noFill() every
  // vertex, matching Surface_Wire) into whichever target actually fits:
  // a chunked QUADS/TRIANGLES shape for the overwhelmingly common 4- and
  // 3-vertex cases (no GLU tessellation needed, so no per-shape retained
  // tessellation memory - see WIN3D_CACHE_CHUNK_POLYGONS's own comment
  // for why these are chunked rather than one unbounded shape each), or
  // a one-off generic-mode child for anything else (5+-sided n-gons),
  // added to fallbackGroup - same as every face/subface used to be
  // built, just now only for the rare case that still needs it.
  void emitPolygon (PShape fallbackGroup, float[][] verts, float[][] colors) {
    int n = verts.length;

    PShape target = null;

    if (n == 4) {
      if ((this.win3DCache_quadsChunk == null) || (this.win3DCache_quadsChunkCount >= WIN3D_CACHE_CHUNK_POLYGONS)) {
        if (this.win3DCache_quadsChunk != null) {
          this.win3DCache_quadsChunk.endShape();
          fallbackGroup.addChild(this.win3DCache_quadsChunk);
        }
        this.win3DCache_quadsChunk = createShape();
        this.win3DCache_quadsChunk.beginShape(QUADS);
        this.win3DCache_quadsChunk.noStroke();
        this.win3DCache_quadsChunkCount = 0;
      }
      target = this.win3DCache_quadsChunk;
      this.win3DCache_quadsChunkCount++;
    } else if (n == 3) {
      if ((this.win3DCache_trianglesChunk == null) || (this.win3DCache_trianglesChunkCount >= WIN3D_CACHE_CHUNK_POLYGONS)) {
        if (this.win3DCache_trianglesChunk != null) {
          this.win3DCache_trianglesChunk.endShape();
          fallbackGroup.addChild(this.win3DCache_trianglesChunk);
        }
        this.win3DCache_trianglesChunk = createShape();
        this.win3DCache_trianglesChunk.beginShape(TRIANGLES);
        this.win3DCache_trianglesChunk.noStroke();
        this.win3DCache_trianglesChunkCount = 0;
      }
      target = this.win3DCache_trianglesChunk;
      this.win3DCache_trianglesChunkCount++;
    }

    if (target != null) {
      for (int j = 0; j < n; j++) {
        if (colors == null) target.noFill();
        else target.fill(colors[j][1], colors[j][2], colors[j][3], colors[j][0]);
        target.vertex(verts[j][0], verts[j][1], verts[j][2]);
      }
    } else {
      PShape child = createShape();
      child.beginShape();
      child.noStroke();
      for (int j = 0; j < n; j++) {
        if (colors == null) child.noFill();
        else child.fill(colors[j][1], colors[j][2], colors[j][3], colors[j][0]);
        child.vertex(verts[j][0], verts[j][1], verts[j][2]);
      }
      child.endShape(CLOSE);
      fallbackGroup.addChild(child);
    }
  }

  PShape build_win3DCache () {

    PShape group = createShape(GROUP);

    this.resetChunkState();

    this.win3DCache_gridPointsX = new ArrayList<Float>();
    this.win3DCache_gridPointsY = new ArrayList<Float>();
    this.win3DCache_gridPointsZ = new ArrayList<Float>();
    this.win3DCache_gridFaces = new ArrayList<int[]>();

    ArrayList<float[][]> edgePolygons = this.displayEdges ? new ArrayList<float[][]>() : null;

    int PAL_type = SHADE.get_PAL_type();
    int PAL_direction = SHADE.get_PAL_direction();
    float PAL_multiplier = SHADE.get_PAL_multiplier();

    // Computed once per build, not once per face - see
    // excludedFromFaceGrid()'s own comment for what this changes (glass
    // only, never IFC_MATERIAL_INDOOR_SPACE/IFC_MATERIAL_OUTDOOR_SPACE
    // themselves, which are always excluded regardless) and why.
    float[] cameraPos = WIN3D.cameraPositionScaled();
    boolean cameraInsideASpace = this.isPointInsideAnySpaceBoundingBox(cameraPos[0], cameraPos[1], cameraPos[2]);

    for (int f = 0; f < this.nodes.length; f++) {

      int vsb = this.getVisibility(f);

      if (vsb > 0) {

        int mt = this.getMaterial(f);

        int tessellation = this.getTessellation(f);

        int totalNumberOfSubs = 1;
        if (this.getMaterial(f) == 0) {
          tessellation += this.displayTessellation;
        }
        if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

        // Same getPhaseRatioScaledVertices() as draw()'s own base_Vertices
        // - this is a parallel port of that geometry (build_win3DCache()'s
        // own leading comment), so it has to stay in lockstep or the
        // cached WIN3D mesh would drift out of sync with what draw()
        // itself would have rendered. The one exception is
        // SHADE.Face_PhaseRatioOverlay (shade.pde's own comment on why) -
        // this interactive-only mode reads getRawVertices() instead, so
        // it draws the original, un-shrunk polygon rather than the true
        // as-built one every other mode (and every exporter) shows.
        float[][] base_Vertices = (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay) ? this.getRawVertices(f) : this.getPhaseRatioScaledVertices(f);

        // Resolved once per face, like mt above, not once per vertex -
        // Area is a face-level scalar (SHADE.vertexRender_Vertex_Area's
        // own comment), so every vertex of this face paints the same flat
        // color. Modify3D.faceNormalUnit()/polygonArea3D() are both
        // Newell-style sum-over-every-edge formulas, so this already
        // handles ngons and concave (non-convex) faces correctly, not
        // just triangles/convex ones - no new area algorithm needed.
        float faceArea = Modify3D.polygonArea3D(base_Vertices, Modify3D.faceNormalUnit(base_Vertices));

        // Same once-per-face treatment as faceArea above - also a
        // face-level flat-color scalar, trivial to fetch (unlike Area, no
        // geometry math needed: it's already stored directly on the face).
        float facePhaseRatio = this.getPhaseRatio(f);

        for (int n = 0; n < totalNumberOfSubs; n++) {

          float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);

          float[][] verts = new float[subFace.length][3];
          float[][] colors = (WIN3D.shadingMode == SHADE.Surface_Wire) ? null : new float[subFace.length][4];
          float[][] edgePolygon = this.displayEdges ? new float[subFace.length][3] : null;

          for (int s = 0; s < subFace.length; s++) {

            if (colors != null) {

              float[] COL = {
                255, 255, 255, 255
              };

              int s_next = (s + 1) % subFace.length;
              int s_prev = (s + subFace.length - 1) % subFace.length;

              if (WIN3D.shadingMode == SHADE.Global_Solar) {

                COL = SHADE.vertexRender_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Vertex_Solar) {

                COL = SHADE.vertexRender_Vertex_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Vertex_Solid) {

                COL = SHADE.vertexRender_Vertex_Solid(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Vertex_Elevation) {

                COL = SHADE.vertexRender_Vertex_Elevation(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Face_Area) {

                COL = SHADE.vertexRender_Vertex_Area(faceArea, PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Face_PhaseRatio) {

                COL = SHADE.vertexRender_Vertex_PhaseRatio(facePhaseRatio, PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay) {

                // Same color call as Face_PhaseRatio above, just painted
                // onto the original (un-shrunk) base_Vertices this
                // branch's own geometry line above already picked.
                COL = SHADE.vertexRender_Vertex_PhaseRatio(facePhaseRatio, PAL_type, PAL_direction, PAL_multiplier);
              }

              if (WIN3D.shadingMode == SHADE.Surface_Materials) {
                COL = SHADE.vertexRender_Surface_Materials(mt);
              }

              if (WIN3D.shadingMode == SHADE.Surface_White) {
                COL = SHADE.vertexRender_Surface_White(255);
              }

              colors[s] = COL;
            }

            float px =  subFace[s][0] * overallScale * WIN3D.scale;
            float py = -subFace[s][1] * overallScale * WIN3D.scale;
            float pz =  subFace[s][2] * overallScale * WIN3D.scale;

            verts[s][0] = px;
            verts[s][1] = py;
            verts[s][2] = pz;

            if (this.displayEdges) {
              edgePolygon[s][0] = px;
              edgePolygon[s][1] = py;
              edgePolygon[s][2] = pz;
            }
          }

          emitPolygon(group, verts, colors);

          // The raycasting grid gets this sub-face's own real
          // triangulation (PolygonHoles.triangulate() - see its own
          // comment) rather than the whole sub-face handed over as one
          // N-gon: isIntersectedFaces.pde's own >3-point fallback fans
          // every face it's given from that face's vertex-average
          // centroid, which - for a concave sub-face, including exactly
          // the shape PolygonHoles.mergeHolesIntoOuterLoop() produces
          // when bridging a hole in - routinely covered part of the
          // hole's own, supposedly-transparent area with phantom
          // shadow-casting triangles. Triangulating here, once, when the
          // grid itself is built, means isIntersectedFaces.pde never
          // has to re-derive this face's shape from scratch per ray; it
          // only ever sees real triangles from this point on, for which
          // its own 3-point branch is already exact. Still skipped
          // entirely for a face this.excludedFromFaceGrid() (above)
          // says to leave out, same as before.
          if (!this.excludedFromFaceGrid(mt, cameraInsideASpace)) {
            ArrayList<PVector> subFaceLoop = new ArrayList<PVector>();
            for (int s = 0; s < subFace.length; s++) {
              subFaceLoop.add(new PVector(subFace[s][0], subFace[s][1], subFace[s][2]));
            }

            for (int[] triangle : PolygonHoles.triangulate(subFaceLoop)) {
              int[] gridFace = new int[3];
              for (int t = 0; t < 3; t++) {
                PVector p = subFaceLoop.get(triangle[t]);
                gridFace[t] = this.win3DCache_gridPointsX.size();
                this.win3DCache_gridPointsX.add(p.x);
                this.win3DCache_gridPointsY.add(p.y);
                this.win3DCache_gridPointsZ.add(p.z);
              }
              this.win3DCache_gridFaces.add(gridFace);
            }
          }

          if (this.displayEdges) edgePolygons.add(edgePolygon);
        }
      }
    }

    this.flushChunks(group);

    // Edges as a LINES-primitive PShape child didn't render reliably inside
    // the GROUP alongside the filled POLYGON children - rather than chase
    // that further blind (no Processing toolchain available here to debug
    // it directly), cache the endpoint data itself and let draw() replay it
    // through the original, already-proven immediate-mode beginShape(LINES)
    // call. Still skips the expensive part (tessellation + per-vertex
    // shading lookups above) on every camera-only frame.
    this.win3DCache_edgePolygons = edgePolygons;

    return group;
  }



  void castShadows () {

    if (this.displayAll) {

      // Every section stores X/Y/Z as a plain WORLD position added AFTER
      // rotation (sections.pde's own getCorners()) - arbitrarySection_
      // rotateWorldToLocal()'s own 3rd return value is the equivalent
      // normal-depth offset; see castShadowsCurrentSection.pde's own
      // identical conversion for Shades_offsetX/Y (the other 2
      // components of this same rotated position).
      float depthOffset = arbitrarySection_rotateWorldToLocal(allSolarImpacts.X, allSolarImpacts.Y, allSolarImpacts.Z, allSolarImpacts.rotX, allSolarImpacts.rotY, allSolarImpacts.rotZ)[2];

      for (int f = 0; f < this.nodes.length; f++) {

        int vsb = this.getVisibility(f);

        if (vsb > 0) {

          int  mt = this.getMaterial(f);
          if (allMaterials.Color[mt][0] > 127) {

            int tessellation = this.getTessellation(f);

            int totalNumberOfSubs = 1;
            if (this.getMaterial(f) == 0) {
              tessellation += this.displayTessellation;
            }
            if (tessellation > 0) totalNumberOfSubs = this.nodes[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));

            float[][] base_Vertices = new float [this.nodes[f].length][3];
            for (int g = 0; g < this.nodes[f].length; g++) {
              int vNo = this.nodes[f][g];
              base_Vertices[g][0] = allPoints.getX(vNo);
              base_Vertices[g][1] = allPoints.getY(vNo);
              base_Vertices[g][2] = allPoints.getZ(vNo);
            }

            for (int n = 0; n < totalNumberOfSubs; n++) {

              float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);
              float[][] subFace_Rotated = subFace;

              for (int s = 0; s < subFace_Rotated.length; s++) {
                // Every section is the same arbitrary-orientation shape
                // now (sections.pde) - always rotate into its local
                // frame with the full 3-axis transform
                // (arbitrarySection.pde), rather than picking between a
                // single-angle vertical-only shortcut and a no-op.
                float[] local = arbitrarySection_rotateWorldToLocal(subFace_Rotated[s][0], subFace_Rotated[s][1], subFace_Rotated[s][2], allSolarImpacts.rotX, allSolarImpacts.rotY, allSolarImpacts.rotZ);

                subFace_Rotated[s][0] = local[0];
                subFace_Rotated[s][1] = local[1];
                subFace_Rotated[s][2] = local[2];
              }

              SHADOW_graphics.beginShape();

              for (int s = 0; s < subFace_Rotated.length; s++) {

                float z = subFace_Rotated[s][2] - depthOffset;
                float x = subFace_Rotated[s][0] - z * SunR_Rotated[1] / SunR_Rotated[3];
                float y = subFace_Rotated[s][1] - z * SunR_Rotated[2] / SunR_Rotated[3];



                if (z >= 0) {

                  // x/y are already in the same local frame
                  // Shades_offsetX/Y is, so no further rotation is
                  // needed here.
                  SHADOW_graphics.vertex((x - Shades_offsetX) * Shades_scaleX, -((y - Shades_offsetY) * Shades_scaleY));
                } else {
                  int s_next = (s + 1) % subFace_Rotated.length;
                  int s_prev = (s + subFace_Rotated.length - 1) % subFace_Rotated.length;

                  float z_prev = subFace_Rotated[s_prev][2] - depthOffset;
                  float x_prev = subFace_Rotated[s_prev][0] - z_prev * SunR_Rotated[1] / SunR_Rotated[3];
                  float y_prev = subFace_Rotated[s_prev][1] - z_prev * SunR_Rotated[2] / SunR_Rotated[3];

                  if (z_prev > 0) {
                    float ratio = z_prev / (z_prev - z);

                    float x_trim = x_prev * (1 - ratio) + x * ratio;
                    float y_trim = y_prev * (1 - ratio) + y * ratio;

                    SHADOW_graphics.vertex((x_trim - Shades_offsetX) * Shades_scaleX, -((y_trim - Shades_offsetY) * Shades_scaleY));
                  }

                  float z_next = subFace_Rotated[s_next][2] - depthOffset;
                  float x_next = subFace_Rotated[s_next][0] - z_next * SunR_Rotated[1] / SunR_Rotated[3];
                  float y_next = subFace_Rotated[s_next][1] - z_next * SunR_Rotated[2] / SunR_Rotated[3];

                  if (z_next > 0) {
                    float ratio = z_next / (z_next - z);

                    float x_trim = x_next * (1 - ratio) + x * ratio;
                    float y_trim = y_next * (1 - ratio) + y * ratio;

                    SHADOW_graphics.vertex((x_trim - Shades_offsetX) * Shades_scaleX, -((y_trim - Shades_offsetY) * Shades_scaleY));
                  }
                }
              }

              SHADOW_graphics.endShape(CLOSE);
            }
          }
        }
      }
    }
  }



  float[] intersect (float[] ray_pnt, float[] ray_dir) {

    float[] ray_normal = funcs.vec3_unit(ray_dir);

    float[][] hitPoint = new float [this.nodes.length][7];

    for (int f = 0; f < hitPoint.length; f++) {
      java.util.Arrays.fill(hitPoint[f], FLOAT_undefined);
    }

    for (int f = 0; f < this.nodes.length; f++) {

      int n = this.nodes[f].length;

      if (n > 2) {

        int vsb = this.getVisibility(f);

        if (vsb > 0) {

          float X_intersect = FLOAT_undefined;
          float Y_intersect = FLOAT_undefined;
          float Z_intersect = FLOAT_undefined;
          float dist2intersect = FLOAT_undefined;
          float[] face_norm = {0,0,0};

          boolean InPoly = false;

          if (n == 3) {

            float[] A = allPoints.getPosition(this.nodes[f][0]);
            float[] B = allPoints.getPosition(this.nodes[f][1]);
            float[] C = allPoints.getPosition(this.nodes[f][2]);

            float[] AC = funcs.vec3_diff(A, C);
            float[] BA = funcs.vec3_diff(B, A);

            face_norm = funcs.vec3_cross(AC, BA);

            float face_offset = (
              (A[0] + B[0] + C[0]) * face_norm[0] +
              (A[1] + B[1] + C[1]) * face_norm[1] +
              (A[2] + B[2] + C[2]) * face_norm[2]
            ) / 3.0;

            float R = -funcs.vec3_dot(ray_dir, face_norm);

            if ((R < FLOAT_tiny) && (R > -FLOAT_tiny)) { // the ray is parallel to the plane
              dist2intersect = FLOAT_huge;
            }
            else {
              dist2intersect = (funcs.vec3_dot(ray_pnt, face_norm) - face_offset) / R;

              //if (dist2intersect > 0) {
              if (dist2intersect > FLOAT_tiny) {

                X_intersect = dist2intersect * ray_dir[0] + ray_pnt[0];
                Y_intersect = dist2intersect * ray_dir[1] + ray_pnt[1];
                Z_intersect = dist2intersect * ray_dir[2] + ray_pnt[2];

                float[] P = {X_intersect, Y_intersect, Z_intersect};

                InPoly = funcs.isInside_Triangle(P, A, B, C);
              }
            }
          }
          else {

            int[] tmpFace = new int[n];
            float[] G = {
              0, 0, 0
            };
            for (int j = 0; j < n; j++) {
              tmpFace[j] = this.nodes[f][j];
              G[0] += allPoints.getX(tmpFace[j]) / float(n);
              G[1] += allPoints.getY(tmpFace[j]) / float(n);
              G[2] += allPoints.getZ(tmpFace[j]) / float(n);
            }

            for (int j = 0; j < n; j++) {

              int j_next = (j + 1) % n;

              float[] A = {
                allPoints.getX(this.nodes[f][j]),
                allPoints.getY(this.nodes[f][j]),
                allPoints.getZ(this.nodes[f][j])
              };

              float[] B = {
                allPoints.getX(this.nodes[f][j_next]),
                allPoints.getY(this.nodes[f][j_next]),
                allPoints.getZ(this.nodes[f][j_next])
              };

              float[] AG = funcs.vec3_diff(A, G);
              float[] BG = funcs.vec3_diff(B, G);

              face_norm = funcs.vec3_cross(AG, BG);

              float face_offset = (
                (A[0] + B[0] + G[0]) * face_norm[0] +
                (A[1] + B[1] + G[1]) * face_norm[1] +
                (A[2] + B[2] + G[2]) * face_norm[2]
              ) / 3.0;

              float R = -funcs.vec3_dot(ray_dir, face_norm);

              if ((R < FLOAT_tiny) && (R > -FLOAT_tiny)) { // the ray is parallel to the plane
                dist2intersect = FLOAT_huge;
              }
              else {
                dist2intersect = (funcs.vec3_dot(ray_pnt, face_norm) - face_offset) / R;

                //if (dist2intersect > 0) {
                if (dist2intersect > FLOAT_tiny) {

                  X_intersect = dist2intersect * ray_dir[0] + ray_pnt[0];
                  Y_intersect = dist2intersect * ray_dir[1] + ray_pnt[1];
                  Z_intersect = dist2intersect * ray_dir[2] + ray_pnt[2];

                  float[] P = {X_intersect, Y_intersect, Z_intersect};

                  InPoly = funcs.isInside_Triangle(P, A, B, G);

                }
              }

              if (InPoly) break;
            }
          }

          if (InPoly) {
            hitPoint[f][0] = X_intersect;
            hitPoint[f][1] = Y_intersect;
            hitPoint[f][2] = Z_intersect;
            hitPoint[f][3] = dist2intersect;
            hitPoint[f][4] = face_norm[0];
            hitPoint[f][5] = face_norm[1];
            hitPoint[f][6] = face_norm[2];
          }

        }
      }
    }

    float[] return_point = {-1, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};

    float pre_dist = FLOAT_undefined;

    for (int f = 0; f < this.nodes.length; f++) {

      if (pre_dist > hitPoint[f][3]) {

        pre_dist = hitPoint[f][3];

        return_point[0] = f;
        return_point[1] = hitPoint[f][0];
        return_point[2] = hitPoint[f][1];
        return_point[3] = hitPoint[f][2];
        return_point[4] = hitPoint[f][3];
        return_point[5] = hitPoint[f][4];
        return_point[6] = hitPoint[f][5];
        return_point[7] = hitPoint[f][6];

      }

    }

    return return_point;
  }



  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);

    XML_setInt(parent, "ni", this.nodes.length);
    for (int i = 0; i < this.nodes.length; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      String txt = "";
      for (int j = 0; j < this.nodes[i].length; j++) {
        txt += nf(this.nodes[i][j], 0);
        if (j < this.nodes[i].length - 1) txt += ",";
      }
      XML_setContent(child, txt);

      XML_setInt(child, "material", this.getMaterial(i));
      XML_setInt(child, "tessellation", this.getTessellation(i));
      XML_setInt(child, "layer", this.getLayer(i));
      XML_setInt(child, "visibility", this.getVisibility(i));
      XML_setInt(child, "weight", this.getWeight(i));
      XML_setInt(child, "close", this.getClose(i));
      XML_setString(child, "extraParams", this.getExtraParams(i));
      XML_setFloat(child, "phaseRatio", this.getPhaseRatio(i));
    }

    XML_setBoolean(parent, "displayAll", this.displayAll);
    XML_setBoolean(parent, "showNormalLines", this.showNormalLines);
    XML_setBoolean(parent, "displayEdges", this.displayEdges);
    XML_setInt(parent, "displayTessellation", this.displayTessellation);

    XML_setInt(parent, "activeColorScaleIndex", this.activeColorScaleIndex);
    XML_setInt(parent, "activeColorScaleDirection", this.activeColorScaleDirection);
    XML_setFloat(parent, "activeColorScaleFactor", this.activeColorScaleFactor);
    XML_setInt(parent, "passiveColorScaleIndex", this.passiveColorScaleIndex);
    XML_setInt(parent, "passiveColorScaleDirection", this.passiveColorScaleDirection);
    XML_setFloat(parent, "passiveColorScaleFactor", this.passiveColorScaleFactor);
    XML_setInt(parent, "areaColorScaleIndex", this.areaColorScaleIndex);
    XML_setInt(parent, "areaColorScaleDirection", this.areaColorScaleDirection);
    XML_setFloat(parent, "areaColorScaleFactor", this.areaColorScaleFactor);
    XML_setInt(parent, "phaseRatioColorScaleIndex", this.phaseRatioColorScaleIndex);
    XML_setInt(parent, "phaseRatioColorScaleDirection", this.phaseRatioColorScaleDirection);
    XML_setFloat(parent, "phaseRatioColorScaleFactor", this.phaseRatioColorScaleFactor);
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);
    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);
    this.nodes = new int [0][0];

    XML[] children = parent.getChildren("item");

    for (int i = 0; i < ni; i++) {
      String txt = XML_getContent(children[i]);
      String[] parts = split(txt, ",");
      int nj = parts.length;
      int[][] newItem = new int [1][nj];
      for (int j = 0; j < nj; j++) {
        newItem[0][j] = int(parts[j]);
      }
      this.nodes = (int[][]) concat(this.nodes, newItem);

      this.setMaterial(i, children[i].getInt("material"));
      this.setTessellation(i, children[i].getInt("tessellation"));
      this.setLayer(i, children[i].getInt("layer"));
      // Falls back to 1 (visible) for a save file written before
      // visibility existed at all, instead of XML's own bare
      // getInt(String) default of 0 (hidden) - same "omitted means
      // visible" convention now used by Solids/Model1Ds/Model2Ds/
      // Cameras/Sections (see e.g. solids.pde's own from_XML).
      this.setVisibility(i, children[i].getInt("visibility", 1));
      this.setWeight(i, children[i].getInt("weight"));
      this.setClose(i, children[i].getInt("close"));
      // Falls back to "" (this field's own "nothing here" default) for a
      // save file written before extraParams existed at all - see the
      // 3-arg XML_getString() overload's own comment (xmlHelpers.pde).
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
      // Falls back to 1 (this field's own default - see its own
      // declaration comment above for why) for a save file written
      // before phaseRatio existed at all - same fallback convention as
      // extraParams/visibility above.
      this.setPhaseRatio(i, XML_getFloat(children[i], "phaseRatio", 1));
    }

    this.displayAll = XML_getBoolean(parent, "displayAll");
    this.showNormalLines = XML_getBoolean(parent, "showNormalLines");
    this.displayEdges = XML_getBoolean(parent, "displayEdges");
    this.displayTessellation = XML_getInt(parent, "displayTessellation");

    this.activeColorScaleIndex = XML_getInt(parent, "activeColorScaleIndex");
    this.activeColorScaleDirection = XML_getInt(parent, "activeColorScaleDirection");
    this.activeColorScaleFactor = XML_getFloat(parent, "activeColorScaleFactor");
    this.passiveColorScaleIndex = XML_getInt(parent, "passiveColorScaleIndex");
    this.passiveColorScaleDirection = XML_getInt(parent, "passiveColorScaleDirection");
    this.passiveColorScaleFactor = XML_getFloat(parent, "passiveColorScaleFactor");
    // Fall back to this field's own defaults (not to_XML()'s raw-get 0/0/0)
    // for a save file written before Area shading existed at all - same
    // fallback convention as extraParams/phaseRatio above.
    this.areaColorScaleIndex = XML_getInt(parent, "areaColorScaleIndex", 9);
    this.areaColorScaleDirection = XML_getInt(parent, "areaColorScaleDirection", 0);
    this.areaColorScaleFactor = XML_getFloat(parent, "areaColorScaleFactor", 1);
    this.phaseRatioColorScaleIndex = XML_getInt(parent, "phaseRatioColorScaleIndex", 10);
    this.phaseRatioColorScaleDirection = XML_getInt(parent, "phaseRatioColorScaleDirection", 1);
    this.phaseRatioColorScaleFactor = XML_getFloat(parent, "phaseRatioColorScaleFactor", 1);
  }

}

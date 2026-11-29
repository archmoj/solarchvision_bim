class SHADE {

  final static String CLASS_STAMP = "shade";

  final static int Surface_Wire       = 0;
  final static int Surface_White      = 1;
  final static int Surface_Materials  = 2;
  final static int Global_Solar       = 3;
  final static int Vertex_Solar       = 4;
  final static int Vertex_Solid       = 5;
  final static int Vertex_Elevation   = 6;
  final static int Face_Area          = 7;
  final static int Face_PhaseRatio    = 8;
  final static int Face_PhaseRatioOverlay = 9; // same per-face coloring as Face_PhaseRatio above (same vertexRender_Vertex_PhaseRatio() call, same phaseRatioColorScale* triple) - the only difference is which geometry build_win3DCache() draws it on: Face_PhaseRatio shows the true as-built (phase-ratio-scaled) polygon, this mode shows the original, un-shrunk one instead, so the color alone - not also the shrunk size - carries the phase-ratio information. Interactive-viewport-only; no exporter ever reads WIN3D.shadingMode, so this has no effect on exported geometry (see getRawVertices()'s own comment, faces.pde)
  final static int Options_num        = 10;

  float impactValueToU (float val, float PAL_multiplier) {
    float _u = FLOAT_undefined;
    if (WIN3D.impactTypeIndex == Impact_ACTIVE)  _u = (0.2 * PAL_multiplier * val);
    if (WIN3D.impactTypeIndex == Impact_PASSIVE) _u = 0.5 + 0.5 * (0.2 * PAL_multiplier * val);
    return _u;
  }

  float[] vertexRender_Surface_White (int c) {
    return new float[] { c, c, c, c };
  }

  float[] vertexRender_Surface_Materials (int mt) {
    return new float[] {
      allMaterials.Color[mt][0], allMaterials.Color[mt][1],
      allMaterials.Color[mt][2], allMaterials.Color[mt][3]
    };
  }

  float[] vertexRender_Vertex_Solar (float[] VERTEX_now, float[] VERTEX_prev, float[] VERTEX_next, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Vertex_Solar(VERTEX_now, VERTEX_prev, VERTEX_next, PAL_type, PAL_direction, PAL_multiplier);
    float[] COL = {0, 0, 0, 0}; // default color for undefined values
    if (is_defined(_u)) {
      COL = PAINT.getColorStyle(PAL_type, _u);
    }
    return COL;
  }

  float vertexU_Vertex_Solar (float[] VERTEX_now, float[] VERTEX_prev, float[] VERTEX_next, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float val = this.get_SolarImpact_atXYZ(
      VERTEX_now[0],  VERTEX_now[1],  VERTEX_now[2],
      VERTEX_prev[0], VERTEX_prev[1], VERTEX_prev[2],
      VERTEX_next[0], VERTEX_next[1], VERTEX_next[2]
    );
    float _u = FLOAT_undefined;
    if (is_defined(val)) {
      _u = applyPalDirection(this.impactValueToU(val, PAL_multiplier), PAL_direction);
    }
    return _u;
  }

  float get_SolarImpact_atXYZ (float x, float y, float z, float x2, float y2, float z2, float x3, float y3, float z3) {
    float v = FLOAT_undefined;
    int q = this.findID_SolarImpact_atXYZ(x, y, z, x2, y2, z2, x3, y3, z3);
    // impactDisplayDay < VertexSolar_amounts[WIN3D.impactTypeIndex].length
    // mirrors win3DOverlay_dataFresh()'s own guard on allSolarImpacts.Image
    // (solarImpacts.pde) and drawViewport2DLayers.pde's own on
    // STUDY.dayHighlightCandidates - the same "End Day" shrink leaves
    // impactDisplayDay pointing past whatever's actually been (re)baked
    // can reach here too: VertexSolar_amounts is sized off STUDY.endDay at
    // global_functions.pde's own (re)allocation, but "End Day"'s own
    // OnChange (react.applyCaseBarAndBake) only flags that stale - the
    // actual resize/rebake happens incrementally, over however many later
    // frames draw_WIN3D_layers() takes to work through it - and unlike
    // those two call sites, nothing upstream already gates reaching this
    // one on that data being fresh: WIN3D.shadingMode == Vertex_Solar is
    // this path's only other condition (faces.pde/land3D.pde), unrelated
    // to whether this particular array has caught up yet. Without this,
    // a stale impactDisplayDay here throws ArrayIndexOutOfBoundsException
    // instead of just rendering a visibly stale value.
    if ((q >= 0) && (VertexSolar_amounts != null) &&
        (impactDisplayDay < VertexSolar_amounts[WIN3D.impactTypeIndex].length)) {
      v = VertexSolar_amounts[WIN3D.impactTypeIndex][impactDisplayDay][q];
    }
    return v;
  }

  int findID_SolarImpact_atXYZ (float x, float y, float z, float x2, float y2, float z2, float x3, float y3, float z3) {
    for (int q = 0; q < VertexSolar_XYZ.length; q++) {
      float[] row = VertexSolar_XYZ[q];
      if (row[0] == x  && row[1] == y  && row[2] == z  &&
          row[3] == x2 && row[4] == y2 && row[5] == z2 &&
          row[6] == x3 && row[7] == y3 && row[8] == z3) {
        return q;
      }
    }
    return -1;
  }

  float[] vertexRender_Vertex_Solid (float[] VERTEX_now, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Vertex_Solid(VERTEX_now, PAL_type, PAL_direction, PAL_multiplier);
    return PAINT.getColorStyle(PAL_type, _u);
  }

  float vertexU_Vertex_Solid (float[] VERTEX_now, int PAL_type, int PAL_direction, float PAL_multiplier) {
    allSolidImpacts.complex = 0;
    float val = allSolidImpacts.get_Impact_atXYZ(VERTEX_now[0], VERTEX_now[1], VERTEX_now[2]);
    float _u = 0.5 + 0.5 * (PAL_multiplier * val);
    return applyPalDirection(_u, PAL_direction);
  }

  float[] vertexRender_Vertex_Elevation (float[] VERTEX_now, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Vertex_Elevation(VERTEX_now, PAL_type, PAL_direction, PAL_multiplier);
    return PAINT.getColorStyle(PAL_type, _u);
  }

  float vertexU_Vertex_Elevation (float[] VERTEX_now, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = 0.5 + 0.5 * (PAL_multiplier * VERTEX_now[2]);
    return applyPalDirection(_u, PAL_direction);
  }

  // Unlike every other mode above, a face's area is a single scalar for
  // the whole face (Modify3D.polygonArea3D(), computed once per face in
  // faces.pde's build_win3DCache() - not once per vertex), so this paints
  // the face a single flat color rather than varying smoothly the way
  // Vertex_Elevation's own per-vertex z does. Direct mapping, like
  // Impact_ACTIVE's own "_u = 0.2 * multiplier * val" in impactValueToU()
  // above (not Elevation's "0.5 + 0.5 * multiplier * val" sandwich) - area
  // is never negative, so there's no "below zero" half to center away
  // from, and the whole palette is spent on the 0-and-up range real
  // geometry can actually produce. See drawPaletteSegment()'s own comment
  // (viewport3D.pde) for how the legend's own numbers invert this.
  float[] vertexRender_Vertex_Area (float area, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Vertex_Area(area, PAL_type, PAL_direction, PAL_multiplier);
    return PAINT.getColorStyle(PAL_type, _u);
  }

  float vertexU_Vertex_Area (float area, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = 0.5 * (PAL_multiplier * area);
    return applyPalDirection(_u, PAL_direction);
  }

  // Also a face-level flat-color scalar (allFaces.getPhaseRatio(f), not
  // vertex-varying), but unlike Area/Elevation it's already naturally in
  // [0, 1] by construction (the field's own clamp-on-write in faces.pde).
  // The palette's own styles (e.g. style 17/18's DRYWCBD(2*(j-0.5))) treat
  // j in [0, 1] as their natural domain too, 0.5 as the center - so this
  // maps phaseRatio straight onto u (PAL_multiplier as a plain contrast
  // knob, default 1 = direct passthrough), instead of the Area/Elevation
  // "0.5 + 0.5*multiplier*val" sandwich, which would waste the bottom
  // half of every palette on a value that can never go negative.
  float[] vertexRender_Vertex_PhaseRatio (float phaseRatio, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Vertex_PhaseRatio(phaseRatio, PAL_type, PAL_direction, PAL_multiplier);
    return PAINT.getColorStyle(PAL_type, _u);
  }

  float vertexU_Vertex_PhaseRatio (float phaseRatio, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = PAL_multiplier * phaseRatio;
    return applyPalDirection(_u, PAL_direction);
  }

  float[] vertexRender_Global_Solar (float[] VERTEX_now, float[] VERTEX_prev, float[] VERTEX_next, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float _u = this.vertexU_Global_Solar(VERTEX_now, VERTEX_prev, VERTEX_next, PAL_type, PAL_direction, PAL_multiplier);
    float[] COL = {63, 63, 63, 127}; // default color for undefined values
    if (is_defined(_u)) {
      COL = PAINT.getColorStyle(PAL_type, _u);
    }
    return COL;
  }

  int[] get_SkyBucket (float[] VERTEX_now, float[] VERTEX_prev, float[] VERTEX_next) {
    PVector U = new PVector(VERTEX_next[0] - VERTEX_now[0], VERTEX_next[1] - VERTEX_now[1], VERTEX_next[2] - VERTEX_now[2]);
    PVector V = new PVector(VERTEX_prev[0] - VERTEX_now[0], VERTEX_prev[1] - VERTEX_now[1], VERTEX_prev[2] - VERTEX_now[2]);
    PVector UV = U.cross(V);

    float[] W = { UV.x, UV.y, UV.z };
    W = funcs.vec3_unit(W);

    float Alpha = funcs.asin_ang(W[2]);
    float Beta  = funcs.atan2_ang(W[1], W[0]) + 90;

    int inclinationSteps = int(180 / Sky3D.inclinationStep);
    int dirSteps   = int(360 / Sky3D.orientationStep);

    int a = int((Alpha + 90) / Sky3D.inclinationStep);
    int b = int(Beta / Sky3D.orientationStep);

    if (a < 0) a += inclinationSteps;
    if (b < 0) b += dirSteps;
    if (a > inclinationSteps) a -= inclinationSteps;
    if (b > dirSteps)   b -= dirSteps;

    return new int[] { a, b };
  }

  float vertexU_Global_Solar (float[] VERTEX_now, float[] VERTEX_prev, float[] VERTEX_next, int PAL_type, int PAL_direction, float PAL_multiplier) {
    int[] bucket = this.get_SkyBucket(VERTEX_now, VERTEX_prev, VERTEX_next);
    float valuesSUM = GlobalSolar[WIN3D.impactTypeIndex][impactDisplayDay][bucket[0]][bucket[1]];

    float _u = FLOAT_undefined;
    if (is_defined(valuesSUM)) {
      _u = applyPalDirection(this.impactValueToU(valuesSUM, PAL_multiplier), PAL_direction);
    }
    return _u;
  }

  boolean isSolarImpactShade () {
    return (WIN3D.shadingMode == SHADE.Global_Solar) || (WIN3D.shadingMode == SHADE.Vertex_Solar);
  }

  int get_PAL_type () {
    int PAL_type = 0;
    if (isSolarImpactShade()) {
      if (WIN3D.impactTypeIndex == Impact_ACTIVE)  PAL_type = allFaces.activeColorScaleIndex;
      if (WIN3D.impactTypeIndex == Impact_PASSIVE) PAL_type = allFaces.passiveColorScaleIndex;
    }
    if (WIN3D.shadingMode == SHADE.Vertex_Solid)     PAL_type = allSolids.colorScaleIndex;
    if (WIN3D.shadingMode == SHADE.Vertex_Elevation) PAL_type = Terrain.colorScaleIndex;
    if (WIN3D.shadingMode == SHADE.Face_Area)      PAL_type = allFaces.areaColorScaleIndex;
    if ((WIN3D.shadingMode == SHADE.Face_PhaseRatio) || (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay))  PAL_type = allFaces.phaseRatioColorScaleIndex;
    return PAL_type;
  }

  int get_PAL_direction () {
    int PAL_direction = 1;
    if (isSolarImpactShade()) {
      if (WIN3D.impactTypeIndex == Impact_ACTIVE)  PAL_direction = allFaces.activeColorScaleDirection;
      if (WIN3D.impactTypeIndex == Impact_PASSIVE) PAL_direction = allFaces.passiveColorScaleDirection;
    }
    if (WIN3D.shadingMode == SHADE.Vertex_Solid)     PAL_direction = allSolids.colorScaleDirection;
    if (WIN3D.shadingMode == SHADE.Vertex_Elevation) PAL_direction = Terrain.colorScaleDirection;
    if (WIN3D.shadingMode == SHADE.Face_Area)      PAL_direction = allFaces.areaColorScaleDirection;
    if ((WIN3D.shadingMode == SHADE.Face_PhaseRatio) || (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay))  PAL_direction = allFaces.phaseRatioColorScaleDirection;
    return PAL_direction;
  }

  float get_PAL_multiplier () {
    float PAL_multiplier = 1;
    if (isSolarImpactShade()) {
      if (WIN3D.impactTypeIndex == Impact_ACTIVE)  PAL_multiplier = allFaces.activeColorScaleFactor;
      if (WIN3D.impactTypeIndex == Impact_PASSIVE) PAL_multiplier = allFaces.passiveColorScaleFactor;
      PAL_multiplier = STUDY.paletteColorScaleMultiplier(PAL_multiplier);
    }
    if (WIN3D.shadingMode == SHADE.Vertex_Solid)     PAL_multiplier = allSolids.colorScaleFactor;
    if (WIN3D.shadingMode == SHADE.Vertex_Elevation) PAL_multiplier = Terrain.colorScaleFactor;
    if (WIN3D.shadingMode == SHADE.Face_Area)      PAL_multiplier = allFaces.areaColorScaleFactor;
    if ((WIN3D.shadingMode == SHADE.Face_PhaseRatio) || (WIN3D.shadingMode == SHADE.Face_PhaseRatioOverlay))  PAL_multiplier = allFaces.phaseRatioColorScaleFactor;
    return PAL_multiplier;
  }

}

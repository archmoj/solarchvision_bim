class Polylines {

  final static String CLASS_STAMP = "polyline";

  // Per-polyline curve interpolation. CURVE_STRAIGHT is the original
  // behavior (straight segments, optionally bulged by weight - see
  // draw() below). CURVE_SPLINE instead runs a Catmull-Rom/cardinal
  // spline through every vertex (add_Spline()), where weight is
  // repurposed as a tension control rather than a directional bulge -
  // see draw()'s own comment on the spline branch for the formula.
  final static int CURVE_STRAIGHT = 0;
  final static int CURVE_SPLINE = 1;

  Polylines () { // constructor
    makeEmpty(0);
  }

  boolean displayAll = true;

  int[][] nodes;
  int[][] options;
  // Parallel to options/nodes, one row per item: {cx, cy, cz, r, rot,
  // totalAngle, segments} - the circle add_Arc() originally sampled this
  // item from, "segments" being its own "n" (number of straight chords
  // TotalAngle was divided into - NOT necessarily the same as this item's
  // current vertex count: a full circle auto-closes and drops its
  // would-be-duplicate last vertex, a partial arc keeps it, and either can
  // separately end up getClose()==1 or 0 depending on what was passed in,
  // so this can't be safely re-derived from vertex count + getClose() -
  // it's stored directly instead). Only meaningful when getIsArc(n)==1
  // (see options column 7); zero/unused otherwise. Lets draw() re-sample
  // the TRUE circle at whatever tessellation level is currently set,
  // rather than only ever subdividing the straight polygon edges
  // add_Arc() happened to bake in at creation time (which - like a plain
  // straight Polyline - looks identical no matter how finely it's
  // subdivided).
  float[][] arcParams;

  // Opaque, caller-defined JSON metadata, one entry per item - "" is the
  // canonical "nothing here" value (see extraParamsHelpers.pde's own
  // comment, shared with faces.pde). Parsed lazily, only via
  // getExtraParamsObject()/setExtraParamsObject() below, never during
  // to_XML/from_XML or any structural resize, so this stays a plain
  // String[] exactly parallel to nodes/options/arcParams.
  String[] extraParams;

  // A per-polyline completion fraction, 0..1 - Polylines' own mirror of
  // Faces' phaseRatio field (faces.pde's own comment explains the design:
  // typed/bounded/directly-editable, not folded into extraParams).
  float[] phaseRatio;

  void makeEmpty (int n) {
    beginScene3DChange();

    this.nodes = new int [n][0];
    this.options = new int [n][8];
    this.arcParams = new float [n][7];
    this.extraParams = new String [n];
    java.util.Arrays.fill(this.extraParams, "");
    this.phaseRatio = new float [n];
    java.util.Arrays.fill(this.phaseRatio, 1); // default phaseRatio is 1 (complete) - same convention as faces.pde

    if (allGroups != null) {
      for (int q = 0; q < allGroups.num; q++) {
        allGroups.Polylines[q][0] = 0;
        allGroups.Polylines[q][1] = -1;
      }
    }

    if (Select3D != null) {
      Select3D.deselect_Groups();
      Select3D.deselect_Polylines();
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

  int getCurveType (int n) {
    return this.options[n][6];
  }

  int getIsArc (int n) {
    return this.options[n][7];
  }

  // Returns {cx, cy, cz, r, rot, totalAngle, segments} - only meaningful
  // when getIsArc(n)==1.
  float[] getArcParams (int n) {
    return this.arcParams[n];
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

  void setCurveType (int n, int curveType) {
    this.options[n][6] = curveType;
  }

  void setIsArc (int n, int isArc) {
    this.options[n][7] = isArc;
  }

  void setArcParams (int n, float[] params) {
    this.arcParams[n] = params;
  }

  // Defensive against extraParams being shorter than nodes/options (or
  // null) at the time of the call - never throws, just reads as "no
  // extra params" past the end, same as a genuinely-empty entry would
  // (see faces.pde's own identical getExtraParams()/comment).
  String getExtraParams (int n) {
    if (this.extraParams == null || n < 0 || n >= this.extraParams.length) return "";
    return this.extraParams[n];
  }

  void setExtraParams (int n, String json) {
    this.extraParams[n] = json;
  }

  // Pads (or, in principle, trims) extraParams to exactly this.nodes'
  // own current length, filling any new/missing entries with "" - same
  // self-healing purpose as faces.pde's own ensureExtraParamsLength().
  void ensureExtraParamsLength () {
    if (this.extraParams != null && this.extraParams.length == this.nodes.length) return;
    String[] resized = new String[this.nodes.length];
    int copyLen = (this.extraParams == null) ? 0 : min(this.extraParams.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.extraParams[i];
    for (int i = copyLen; i < resized.length; i++) resized[i] = "";
    this.extraParams = resized;
  }

  // Faces.getPhaseRatio()'s own twin - defensive null/out-of-range read,
  // 1 (this field's own default - see its own declaration comment above).
  float getPhaseRatio (int n) {
    if (this.phaseRatio == null || n < 0 || n >= this.phaseRatio.length) return 1;
    return this.phaseRatio[n];
  }

  // Clamped to 0..1 at the one write path - same reasoning as Faces.setPhaseRatio().
  void setPhaseRatio (int n, float p) {
    this.phaseRatio[n] = constrain(p, 0, 1);
  }

  // ensureExtraParamsLength()'s own counterpart for phaseRatio.
  void ensurePhaseRatioLength () {
    if (this.phaseRatio != null && this.phaseRatio.length == this.nodes.length) return;
    float[] resized = new float[this.nodes.length];
    java.util.Arrays.fill(resized, 1); // any newly-added slot defaults to 1, same as makeEmpty()/create()
    int copyLen = (this.phaseRatio == null) ? 0 : min(this.phaseRatio.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.phaseRatio[i];
    this.phaseRatio = resized;
  }

  // Convenience wrappers around extraParamsHelpers.pde's own shared
  // parse/stringify - nothing else in this file should call
  // JSONObject.parse()/extraParamsFromJSONObject() directly.
  JSONObject getExtraParamsObject (int n) {
    return extraParamsToJSONObject(this.getExtraParams(n));
  }

  void setExtraParamsObject (int n, JSONObject obj) {
    this.setExtraParams(n, extraParamsFromJSONObject(obj));
  }

  // Resets every polyline's own extraParams back to "" (its documented
  // default, above) regardless of selection - see faces.pde's own
  // identical method for the full reasoning (this.nodes.length's own
  // per-class role here is the same as faces.pde's).
  void stripAllExtraParams () {
    this.ensureExtraParamsLength();
    for (int n = 0; n < this.extraParams.length; n++) this.extraParams[n] = "";
  }



  void beginNewPolyline () {

    int[] newPolyline_nodes = {};

    this.create(newPolyline_nodes);
  }


  void add_VertexToLastPolyline (float x, float y, float z) {

    int n = this.nodes.length - 1;

    int[] newVertex = {
      allPoints.create(x, y, z)
    };

    this.nodes[n] = (int[]) concat(this.nodes[n], newVertex);

  }


  int create (int[] f) {

    {

      int[][] newPolyline_options = {
        {
          current_Material, current_Tessellation, current_Layer, current_Visibility, current_Weight, current_Closed, current_CurveType, current_IsArc
        }
      };

      this.options =  (int[][]) concat(this.options, newPolyline_options);

      float[][] newPolyline_arcParams = {
        current_ArcParams
      };

      this.arcParams = (float[][]) concat(this.arcParams, newPolyline_arcParams);

      int[][] newPolyline_nodes = {
        f
      };

      this.nodes = (int[][]) concat(this.nodes, newPolyline_nodes);

      // Reads the same ambient-global current_ExtraParams used above for
      // current_Material/etc. (globalVariables.pde's own comment) - ""
      // by default (this field's own "nothing here" value), or whatever
      // a caller set it to immediately before this call.
      this.extraParams = (String[]) concat(this.extraParams, new String[]{ current_ExtraParams });

      // Same "always starts at phaseRatio 1 (complete)" default as
      // Faces.create() - no creator-default ambient global for phaseRatio.
      this.phaseRatio = (float[]) concat(this.phaseRatio, new float[]{ 1 });
    }

    if (allGroups.num > 0) allGroups.Polylines[allGroups.num - 1][1] = this.nodes.length - 1;

    return(this.nodes.length - 1);
  }


  void add_Polyline (int m, int tes, int lyr, int vsb, int wgt, int clz, float[][] points) {

    current_Material = m;
    current_Tessellation = tes;
    current_Layer = lyr;
    current_Visibility = vsb;
    current_Weight = wgt;
    current_Closed = clz;
    current_CurveType = CURVE_STRAIGHT;
    current_IsArc = 0;

    int[] newPolyline_nodes = new int[points.length];

    for (int i = 0; i < points.length; i++) {
      newPolyline_nodes[i] = allPoints.create(points[i][0], points[i][1], points[i][2]);
    }

    this.create(newPolyline_nodes);
  }


  // Same as add_Polyline() above, except the resulting polyline is
  // drawn as a Catmull-Rom/cardinal spline through every point instead
  // of straight (optionally weight-bulged) segments - see draw()'s own
  // comment on the CURVE_SPLINE branch for the curve formula, and on
  // what wgt means for a spline (tension, not bulge direction).
  void add_Spline (int m, int tes, int lyr, int vsb, int wgt, int clz, float[][] points) {

    current_Material = m;
    current_Tessellation = tes;
    current_Layer = lyr;
    current_Visibility = vsb;
    current_Weight = wgt;
    current_Closed = clz;
    current_CurveType = CURVE_SPLINE;
    current_IsArc = 0;

    int[] newPolyline_nodes = new int[points.length];

    for (int i = 0; i < points.length; i++) {
      newPolyline_nodes[i] = allPoints.create(points[i][0], points[i][1], points[i][2]);
    }

    this.create(newPolyline_nodes);
  }


  void add_Arc (int m, int tes, int lyr, int vsb, int wgt, int clz, float cx, float cy, float cz, float r, int n, float rot, float TotalAngle) {

    float AngleStep = TotalAngle / float(n);
    int EndOfLoop = n;
    if (TotalAngle % 360 == 0) {
      EndOfLoop -= 1;
      clz = 1; // for right closing of a circle
    }

    current_Material = m;
    current_Tessellation = tes;
    current_Layer = lyr;
    current_Visibility = vsb;
    current_Weight = wgt;
    current_Closed = clz;
    current_CurveType = CURVE_STRAIGHT;
    current_IsArc = 1;
    current_ArcParams = new float[] {cx, cy, cz, r, rot, TotalAngle, n};


    int[] newPolyline_nodes = {
      allPoints.create(cx + r * funcs.cos_ang(0), cy + r * funcs.sin_ang(0), cz)
    };
    for (int i = 1; i <= EndOfLoop; i++) {
      float t = i * AngleStep + rot;
      int[] f = {
        allPoints.create(cx + r * funcs.cos_ang(t), cy + r * funcs.sin_ang(t), cz)
      };
      newPolyline_nodes = concat(newPolyline_nodes, f);
    }

    this.create(newPolyline_nodes);
  }



  void draw (int target_window) {


    if (allFaces.displayAll) {

      if (target_window == TypeWindow.WIN3D) {

        WIN3D.graphics.strokeWeight(3);

        WIN3D.graphics.noFill();

        for (int f = 0; f < this.nodes.length; f++) {

          int vsb = this.getVisibility(f);

          if (vsb > 0) {

            int mt = this.getMaterial(f);

            float[] COL = {
              allMaterials.Color[mt][0], allMaterials.Color[mt][1], allMaterials.Color[mt][2], allMaterials.Color[mt][3]
            };

            float weight = 0.25 * this.getWeight(f);

            WIN3D.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

            // +2 here (not stored in the item's own tessellation column)
            // for a Spline or an Arc specifically: at the item's own,
            // unmodified tessellation level, tes=0 (1 subdivision per
            // segment) renders no curve at all regardless of curve type
            // - only each pair of points' own exact positions get
            // plotted, hiding a spline's bulge and an arc's true-circle
            // roundness alike (see this file's own CURVE_SPLINE/isArc
            // comments). This keeps getTessellation()/the Tessellation
            // tool/the saved XML value exactly what was set, boosting
            // only what actually gets drawn - a plain (non-arc) straight
            // Polyline is untouched, since more subdivisions alone would
            // never show anything on it anyway (see draw()'s own CURVE_STRAIGHT
            // branch comment).
            int tessellationLevel = this.getTessellation(f);
            if ((this.getCurveType(f) == CURVE_SPLINE) || (this.getIsArc(f) == 1)) {
              tessellationLevel += 2;
            }
            int tessellation = int(pow(2, tessellationLevel));

            // so that single line to appear!
            if((tessellation == 1) && (this.nodes[f].length == 2)) tessellation = 2;

            float[][] base_Vertices = new float [this.nodes[f].length][3];
            for (int j = 0; j < this.nodes[f].length; j++) {
              int vNo = this.nodes[f][j];
              base_Vertices[j][0] = allPoints.getX(vNo);
              base_Vertices[j][1] = allPoints.getY(vNo);
              base_Vertices[j][2] = allPoints.getZ(vNo);
            }


            WIN3D.graphics.beginShape();

            int div = base_Vertices.length;

            for (int j = 0; j < base_Vertices.length; j++) {

              int drawSegment = 1;

              int nA = j % div;
              int nB = (j + 1)  % div;
              int nB_after = (j + 2) % div;
              int nA_before = (j - 1 + div) % div;

              if (this.getClose(f) == 0) { // if not closed

                if (nB_after < nB) nB_after = nB;
                if (nA_before > nA) nA_before = nA;

                if (j == base_Vertices.length - 1) drawSegment = 0;
              }

              if (drawSegment == 1) {

                if (this.getCurveType(f) == CURVE_SPLINE) {

                  // Catmull-Rom/cardinal spline through every vertex -
                  // unlike the CURVE_STRAIGHT branch below, this is a
                  // real interpolating curve (passes exactly through
                  // nA and nB, not just displaced near them), built
                  // from the standard cubic Hermite basis:
                  //   H(t) = h00(t)*P1 + h10(t)*m1 + h01(t)*P2 + h11(t)*m2
                  // with P1/P2 the segment's own two vertices and
                  // m1/m2 their Catmull-Rom tangents, each half the
                  // chord to the *next* neighbor on that side (P0 for
                  // the start, P3 for the end). For a closed polyline,
                  // P0/P3 simply wrap around (nA_before/nB_after
                  // above already do this); for an open one, there is
                  // no neighbor past the first/last vertex, so P0/P3
                  // are instead reflected across that end vertex
                  // (2*end - neighbor) rather than reusing
                  // nA_before/nB_after, which the CURVE_STRAIGHT
                  // branch above deliberately clamps to a zero tangent
                  // at open ends - reflection instead keeps the curve
                  // shaped all the way to its two endpoints.
                  //
                  // getWeight(f) is repurposed here as a tension
                  // control rather than a bulge: tensionScale is 1 at
                  // weight 0 (the plain Catmull-Rom curve), shrinks
                  // toward 0 as weight rises toward +20 (flattening
                  // the curve toward the straight polyline - at
                  // weight 20 the tangents vanish and each segment
                  // becomes a plain ease-in/ease-out blend between its
                  // two vertices), and grows past 1 as weight falls
                  // toward -20 (exaggerating the curve's overshoot
                  // beyond its vertices).

                  float[] P0 = {0, 0, 0};
                  float[] P3 = {0, 0, 0};

                  if (this.getClose(f) == 1) {
                    for (int i = 0; i < 3; i++) {
                      P0[i] = base_Vertices[nA_before][i];
                      P3[i] = base_Vertices[nB_after][i];
                    }
                  } else {
                    if (nA == 0) {
                      for (int i = 0; i < 3; i++) {
                        P0[i] = 2 * base_Vertices[nA][i] - base_Vertices[nB][i];
                      }
                    } else {
                      for (int i = 0; i < 3; i++) {
                        P0[i] = base_Vertices[nA - 1][i];
                      }
                    }
                    if (nB == div - 1) {
                      for (int i = 0; i < 3; i++) {
                        P3[i] = 2 * base_Vertices[nB][i] - base_Vertices[nA][i];
                      }
                    } else {
                      for (int i = 0; i < 3; i++) {
                        P3[i] = base_Vertices[nB + 1][i];
                      }
                    }
                  }

                  float tensionScale = 1.0 - (this.getWeight(f) / 20.0);

                  float[] m1 = {0, 0, 0};
                  float[] m2 = {0, 0, 0};
                  for (int i = 0; i < 3; i++) {
                    m1[i] = tensionScale * (base_Vertices[nB][i] - P0[i]) / 2.0;
                    m2[i] = tensionScale * (P3[i] - base_Vertices[nA][i]) / 2.0;
                  }

                  for (int q = 0; q <= tessellation; q++) {

                    float t = q / float(tessellation);
                    float t2 = t * t;
                    float t3 = t2 * t;

                    float h00 = 2 * t3 - 3 * t2 + 1;
                    float h10 = t3 - 2 * t2 + t;
                    float h01 = -2 * t3 + 3 * t2;
                    float h11 = t3 - t2;

                    float[] P = {0, 0, 0};
                    for (int i = 0; i < 3; i++) {
                      P[i] = h00 * base_Vertices[nA][i] + h10 * m1[i] + h01 * base_Vertices[nB][i] + h11 * m2[i];
                    }

                    WIN3D.graphics.vertex(P[0] * overallScale * WIN3D.scale, -(P[1] * overallScale * WIN3D.scale), P[2] * overallScale * WIN3D.scale);

                  }
                } else {

                  // Arc-specific setup (see getIsArc()'s own comment): the
                  // angle, around the stored circle, of vertex index nA -
                  // every tessellation sample along this segment is just
                  // that angle plus a fraction of one vertex-to-vertex
                  // angle step, so this re-derives the TRUE circle at
                  // whatever tessellation density is currently set,
                  // instead of only ever subdividing the straight chord
                  // between two already-baked polygon corners. arcP[6] is
                  // the exact segment count add_Arc() originally divided
                  // TotalAngle by - not re-derived from vertex count/
                  // getClose() (see getArcParams()'s own comment on why
                  // that's not safe in general).
                  boolean isArc = (this.getIsArc(f) == 1);
                  float arcAngleStep = 0;
                  float arcAngleA = 0;
                  float[] arcP = null;
                  if (isArc) {
                    arcP = this.getArcParams(f);
                    int numSegments = int(arcP[6]);
                    if (numSegments == 0) {
                      isArc = false; // degenerate (shouldn't happen) - fall back to the straight lerp below
                    } else {
                      arcAngleStep = arcP[5] / float(numSegments);
                      arcAngleA = arcP[4] + nA * arcAngleStep;
                    }
                  }

                  for (int q = 0; q <= tessellation; q++) {

                    float[] P = {0, 0, 0};

                    if (isArc) {
                      float t = q / float(tessellation);
                      float ang = arcAngleA + t * arcAngleStep;
                      P[0] = arcP[0] + arcP[3] * funcs.cos_ang(ang);
                      P[1] = arcP[1] + arcP[3] * funcs.sin_ang(ang);
                      P[2] = arcP[2];
                    } else {
                      for (int i = 0; i < 3; i++) {
                        P[i] = ((tessellation - q) * base_Vertices[nA][i] + q * base_Vertices[nB][i]) / float(tessellation);
                      }
                    }


                    float[] ANG_start = {0, 0, 0};
                    float[] ANG_end = {0, 0, 0};

                    for (int i = 0; i < 3; i++) {
                      ANG_start[i] = base_Vertices[nA][i] - base_Vertices[nA_before][i];

                      ANG_end[i] = base_Vertices[nB][i] - base_Vertices[nB_after][i];
                    }

                    if ((ANG_start[0] != 0) || (ANG_start[1] != 0) || (ANG_start[2] != 0)) {
                      ANG_start = funcs.vec3_unit(ANG_start);
                    }
                    if ((ANG_end[0] != 0) || (ANG_end[1] != 0) || (ANG_end[2] != 0)) {
                      ANG_end = funcs.vec3_unit(ANG_end);
                    }


                    float dist_start = dist(P[0], P[1], P[2], base_Vertices[nA][0], base_Vertices[nA][1], base_Vertices[nA][2]);
                    float dist_end = dist(P[0], P[1], P[2], base_Vertices[nB][0], base_Vertices[nB][1], base_Vertices[nB][2]);

                    for (int i = 0; i < 3; i++) {
                      ANG_start[i] *= dist_start;
                      ANG_end[i] *= dist_end;
                    }

                    for (int i = 0; i < 3; i++) {
                      P[i] += weight * ((tessellation - q) * ANG_start[i] + q * ANG_end[i]) / float(tessellation);
                    }



                    WIN3D.graphics.vertex(P[0] * overallScale * WIN3D.scale, -(P[1] * overallScale * WIN3D.scale), P[2] * overallScale * WIN3D.scale);

                  }
                }
              }

            }

            if (this.getClose(f) == 0) { // if not closed
              WIN3D.graphics.endShape();
            }
            else {
              WIN3D.graphics.endShape(CLOSE);
            }


          }
        }

        WIN3D.graphics.strokeWeight(0);
      }

      // OBJ export - each Polyline becomes one "l v1 v2 ... vn" line
      // statement, the exact same shape import_objects_OBJ()'s own
      // "l" reader (importObj.pde's objHandleLine()) already expects
      // back. Unlike the WIN3D branch above, this does NOT tessellate
      // a CURVE_SPLINE/Arc Polyline into its smooth curve shape - it
      // writes out this Polyline's own raw, authored vertices
      // (this.nodes[f]) exactly as stored, always as straight
      // segments between them. That's not a shortcut taken only here:
      // OBJ's own "l" statement has no arc/curve concept of its own
      // at all (see importObj.pde's own OBJ_IMPORT_CURVES/
      // objImportCurves comment), so a true round-trip through this
      // format was never on the table either way - exporting the
      // control points plainly, the same way a closed loop is written
      // back out by literally repeating its first vertex as its last
      // (objHandleLine()'s own convention for reading one back in), is
      // the simplest faithful choice open to this file format.
      if (target_window == TypeWindow.OBJ3D) {

        for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {

          if (allGroups.getStart_Polyline(OBJ_ID) <= allGroups.getStop_Polyline(OBJ_ID)) {

            if (User3D.exporterMaintainPolygons == 1) {
              obj_lastGroupNumber += 1;
              objOutput.println("g Object3D_" + nf(OBJ_ID, 0) + "_lines");
            }

            // "&& (f < this.nodes.length)" guard: same staleness
            // precaution faces.pde's own OBJ3D export already takes
            // for allGroups' own stored start/stop against this live
            // array - see that file's own comment on it.
            for (int f = allGroups.getStart_Polyline(OBJ_ID); (f <= allGroups.getStop_Polyline(OBJ_ID)) && (f < this.nodes.length); f++) {

              if (this.getVisibility(f) == 0) continue;

              int n = this.nodes[f].length;
              if (n < 2) continue; // not even one real segment - shouldn't happen, but a line needs 2+ points same as objHandleLine()'s own guard

              for (int j = 0; j < n; j++) {
                int vNo = this.nodes[f][j];
                OBJprintVertex(allPoints.getX(vNo), allPoints.getY(vNo), allPoints.getZ(vNo));
              }

              objOutput.print("l");
              for (int j = 1; j <= n; j++) {
                objOutput.print(" " + nf(obj_lastVertexNumber + j, 0));
              }
              if (this.getClose(f) == 1) {
                objOutput.print(" " + nf(obj_lastVertexNumber + 1, 0)); // repeat the first vertex to close the loop - objHandleLine()'s own convention for reading this back in
              }
              objOutput.println("");

              obj_lastVertexNumber += n;
            }
          }
        }
      }
    }
  }




  float[] intersect (float[] ray_pnt, float[] ray_dir) {

    float[] ray_normal = funcs.vec3_unit(ray_dir);

    float[][] hitPoint = new float [this.nodes.length][7];

    for (int f = 0; f < this.nodes.length; f++) {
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

            int[] tmpPolyline = new int[n];
            float[] G = {
              0, 0, 0
            };
            for (int j = 0; j < n; j++) {
              tmpPolyline[j] = this.nodes[f][j];
              G[0] += allPoints.getX(tmpPolyline[j]) / float(n);
              G[1] += allPoints.getY(tmpPolyline[j]) / float(n);
              G[2] += allPoints.getZ(tmpPolyline[j]) / float(n);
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
      XML_setInt(child, "curveType", this.getCurveType(i));
      XML_setInt(child, "isArc", this.getIsArc(i));
      XML_setString(child, "extraParams", this.getExtraParams(i));
      XML_setFloat(child, "phaseRatio", this.getPhaseRatio(i));
      if (this.getIsArc(i) == 1) {
        float[] arcP = this.getArcParams(i);
        XML_setFloat(child, "arcCX", arcP[0]);
        XML_setFloat(child, "arcCY", arcP[1]);
        XML_setFloat(child, "arcCZ", arcP[2]);
        XML_setFloat(child, "arcR", arcP[3]);
        XML_setFloat(child, "arcRot", arcP[4]);
        XML_setFloat(child, "arcTotalAngle", arcP[5]);
        XML_setFloat(child, "arcSegments", arcP[6]);
      }
    }

    XML_setBoolean(parent, "displayAll", this.displayAll);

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
      this.setCurveType(i, children[i].getInt("curveType"));
      this.setIsArc(i, children[i].getInt("isArc"));
      // Falls back to "" (this field's own "nothing here" default) for a
      // save file written before extraParams existed at all - see the
      // 3-arg XML_getString() overload's own comment (xmlHelpers.pde).
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
      // Falls back to 1 (this field's own default) for a save file
      // written before phaseRatio existed - same fallback convention as
      // Faces.from_XML().
      this.setPhaseRatio(i, XML_getFloat(children[i], "phaseRatio", 1));
      if (this.getIsArc(i) == 1) {
        this.setArcParams(i, new float[] {
          XML_getFloat(children[i], "arcCX"),
          XML_getFloat(children[i], "arcCY"),
          XML_getFloat(children[i], "arcCZ"),
          XML_getFloat(children[i], "arcR"),
          XML_getFloat(children[i], "arcRot"),
          XML_getFloat(children[i], "arcTotalAngle"),
          XML_getFloat(children[i], "arcSegments")
        });
      }
    }

    this.displayAll = XML_getBoolean(parent, "displayAll");

  }

}

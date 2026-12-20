class Select3D {

  final static String CLASS_STAMP = "select3D";

  int positionVectorIndex = 2; // 0:X, 1:Y, 2:Z, 3: All
  int rotationVectorIndex = 2; // 0:X, 1:Y, 2:Z
  int scaleVectorIndex = 2; // 0:X, 1:Y, 2:Z, 3:All

  float position = 0;
  float rotation = 0;
  float scale = 0;

  int pivotAlignmentX = 0;
  int pivotAlignmentY = 0;
  int pivotAlignmentZ = 0;


  boolean pivotDisplayReference = true;

  boolean groupDisplayPivot = true;
  boolean groupDisplayEdges = false;
  boolean groupDisplayBox = true;

  boolean faceDisplayEdges = true;
  boolean faceDisplayVertexSelection = false;
  boolean polylineDisplayVertexSelection = false;
  boolean vertexDisplayMarkers = true;
  boolean polylineDisplayVertices = true;
  boolean modifierDisplayBoundingBox = true; // Skew/Twist's shared pivot box + axis triad, drawn while VERTEX category is active


  boolean model2DDisplayBounds = true;
  boolean model1DDisplayBounds = true;
  boolean solidDisplayEdges = true;
  boolean sectionDisplayEdges = true;
  boolean cameraDisplayFrustum = true;
  boolean terrainDisplayVertices = true;

  int[] terrainVertexSelection = new int[0];
  int[] cameraSelection = new int[0];
  int[] sectionSelection = new int[0];
  int[] solidSelection = new int[0];
  int[] model1DSelection = new int[0];
  int[] model2DSelection = new int[0];
  int[] groupSelection = new int[0];
  int[] faceSelection = new int[0];
  int[] vertexSelection = new int[0];
  int[] polylineSelection = new int[0];

  int[] softSelection = new int[0];
  float[] softSelectionFalloff = new float[0];

  float softSelectionFalloffPower = 1;
  float softSelectionFalloffRadius = 2; // 2 = 2m


  float[][] BoundingBox = {
    {
      0, 0, 0, 1, 1, 1, 0, 0, 0
    }
    , {
      0, 0, 0, 1, 1, 1, 0, 0, 0
    }
    , {
      0, 0, 0, 1, 1, 1, 0, 0, 0
    }
  }; // [min|mid|max]





  int[] appendId (int[] arr, int id) {
    int[] out = new int[arr.length + 1];
    arrayCopy(arr, out, arr.length);
    out[arr.length] = id;
    return out;
  }

  int[] removeIdAt (int[] arr, int index) {
    int[] out = new int[arr.length - 1];
    arrayCopy(arr, 0, out, 0, index);
    arrayCopy(arr, index + 1, out, index, arr.length - index - 1);
    return out;
  }

  // Toggles OBJ_ID in/out of an id list according to
  // addNewSelectionToPreviousSelection (0: replace, 1: add, -1: subtract),
  // and returns the resulting array.
  int[] toggleSelection (int[] ids, int OBJ_ID) {

    int found_at = -1;
    int use_it = 0; // 0:nothing 1:add -1:subtract

    if (addNewSelectionToPreviousSelection == 0) use_it = 1;
    if (addNewSelectionToPreviousSelection == 1) use_it = 1;
    if (addNewSelectionToPreviousSelection == -1) use_it = 0;

    if (addNewSelectionToPreviousSelection != 0) {

      for (int o = ids.length - 1; o >= 0; o--) {
        if (ids[o] == OBJ_ID) {
          found_at = o;
          if (addNewSelectionToPreviousSelection == 1) {
            use_it = 0;
          }
          if (addNewSelectionToPreviousSelection == -1) {
            use_it = -1;
          }
          break;
        }
      }
    }

    if (use_it == -1) return removeIdAt(ids, found_at);
    if (use_it == 1) return appendId(ids, OBJ_ID);
    return ids;
  }

  // Returns {0, 1, ..., n-1}. Used by selectAll() to select every object of
  // the current category.
  int[] rangeIds (int n) {
    int[] ids = new int[max(n, 0)];
    for (int i = 0; i < ids.length; i++) ids[i] = i;
    return ids;
  }

  // Returns the ids from 0 up to (but not including) total that are NOT
  // present in `selected`. Used by invertSelection().
  int[] invertedIds (int[] selected, int total) {
    int[] sortedSelected = sort(selected);
    IntList inverted = new IntList();
    int j = 0;
    for (int i = 0; i < total; i++) {
      while (j < sortedSelected.length && sortedSelected[j] < i) j++;
      boolean isSelected = (j < sortedSelected.length && sortedSelected[j] == i);
      if (!isSelected) inverted.append(i);
    }
    return inverted.array();
  }

  // Returns {} if total <= 0, otherwise {total - 1}. Used by selectLast()
  // to select the most recently created object of the current category.
  int[] lastId (int total) {
    if (total > 0) {
      int[] ids = {total - 1};
      return ids;
    }
    return new int[0];
  }

  // Generalizes lastId() above from "the single most recent object" to
  // "the N most recent objects" (ascending index order) - the backing
  // helper for selectLastN()/"Select <category> last N", collapsing a
  // create->select-last->link cycle repeated N times (once per
  // column/row/etc. just created) into a single select-and-link pass.
  // n <= 0 selects nothing, same as lastId(total) would for a total of
  // 0; n >= total selects every object of the category, same as
  // selectAll() - there's no error case here, just clamping, since "the
  // last N" has an obvious, unsurprising meaning either way.
  int[] lastNIds (int total, int n) {
    if (total <= 0 || n <= 0) return new int[0];
    int count = min(n, total);
    int[] ids = new int[count];
    for (int i = 0; i < count; i++) ids[i] = total - count + i;
    return ids;
  }

  String idsToXML (int[] ids) {
    String txt = "";
    int ni = ids.length;
    for (int i = 0; i < ni; i++) {
      txt += nf(ids[i], 0);
      if (i < ni - 1) txt += "|";
    }
    return txt;
  }

  // Called once, right after undoRedo.pde's restoreProjectScene3DSnapshot()
  // restores a historical snapshot, to discard any selected index that
  // no longer exists in the just-restored data.
  //
  // A selection and the data it points into are captured together as
  // part of the SAME snapshot, so in principle they always agree at
  // capture time. But plenty of code that reads a selection does so
  // lazily - calculate_BoundingBox() itself runs a whole frame after
  // whatever changed it (see its own GROUP-branch fix), and the same is
  // true for countless other call sites that index straight into
  // allFaces/allPolylines/allModel1Ds/allModel2Ds/allSolids/allSections/
  // allCameras/allPoints/Terrain/allGroups by a selection's own stored
  // index with no bounds check at all (faces.pde/clone3D.pde/
  // mouseClicked.pde/overlay3D.pde's own earlier fixes were each a
  // genuinely different call site hitting this same underlying risk,
  // one crash report at a time). Rather than keep chasing individual
  // consumers, this clamps the SOURCE once, so every consumer
  // downstream of a restore sees an already-consistent selection -
  // silently dropping whatever's no longer there, the same way a good
  // undo system should, rather than leaving a dangling reference for
  // the next unguarded accessor to find.
  //
  // Scoped to restoreProjectScene3DSnapshot() only, not load_project() - a
  // selection going stale relative to a fresh file's data isn't a
  // scenario Open/Fetch creates the way jumping between historical
  // snapshots does.
  void clampSelectionsToCurrentData () {
    this.faceSelection = clampIds(this.faceSelection, allFaces.nodes.length);
    this.polylineSelection = clampIds(this.polylineSelection, allPolylines.nodes.length);
    this.model1DSelection = clampIds(this.model1DSelection, allModel1Ds.num);
    this.model2DSelection = clampIds(this.model2DSelection, allModel2Ds.num);
    this.solidSelection = clampIds(this.solidSelection, allSolids.DEF.length);
    this.sectionSelection = clampIds(this.sectionSelection, allSections.num);
    this.cameraSelection = clampIds(this.cameraSelection, allCameras.num);
    this.vertexSelection = clampIds(this.vertexSelection, allPoints.getLength());
    clampSoftSelectionToCurrentData(allPoints.getLength());
    this.terrainVertexSelection = clampIds(this.terrainVertexSelection, Terrain.rowCount * Terrain.columnCount);
    this.groupSelection = clampIds(this.groupSelection, allGroups.num);

    selection_changed(); // recomputes the bounding box now, against the now-valid selection, rather than leaving it to whatever next reads it
  }

  int[] clampIds (int[] ids, int validLength) {
    IntList kept = new IntList();
    for (int i = 0; i < ids.length; i++) {
      if ((ids[i] >= 0) && (ids[i] < validLength)) kept.append(ids[i]);
    }
    return kept.array();
  }

  // softSelection/softSelectionFalloff are a parallel pair (id[i] <-> weight[i]),
  // unlike every other selection array here - clampIds() alone would drop
  // stale ids from softSelection but leave softSelectionFalloff untouched,
  // shifting every weight after the first dropped id onto the wrong vertex.
  // This drops both entries together so the pairing survives the clamp.
  void clampSoftSelectionToCurrentData (int validLength) {
    IntList keptIds = new IntList();
    FloatList keptWeights = new FloatList();
    int n = min(this.softSelection.length, this.softSelectionFalloff.length);
    for (int i = 0; i < n; i++) {
      int id = this.softSelection[i];
      if ((id >= 0) && (id < validLength)) {
        keptIds.append(id);
        keptWeights.append(this.softSelectionFalloff[i]);
      }
    }
    this.softSelection = keptIds.array();
    this.softSelectionFalloff = keptWeights.array();
  }

  int[] idsFromXML (String txt) {
    if (txt.equals("")) return new int[0];
    String[] parts = split(txt, "|");
    int[] ids = new int[parts.length];
    for (int i = 0; i < parts.length; i++) {
      ids[i] = int(parts[i]);
    }
    return ids;
  }

  String floatsToXML (float[] values) {
    String txt = "";
    int ni = values.length;
    for (int i = 0; i < ni; i++) {
      txt += nf(values[i], 0, 4).replace("|", "."); // <<<<
      if (i < ni - 1) txt += "|";
    }
    return txt;
  }

  float[] floatsFromXML (String txt) {
    if (txt.equals("")) return new float[0];
    String[] parts = split(txt, "|");
    float[] values = new float[parts.length];
    for (int i = 0; i < parts.length; i++) {
      values[i] = float(parts[i]);
    }
    return values;
  }

  // Appends every index in [start, stop] (inclusive) not already marked in
  // `seen`, in ascending order.
  void appendIndicesInRange (int start, int stop, boolean[] seen, IntList buf) {
    for (int f = start; f <= stop; f++) {
      if (!seen[f]) {
        seen[f] = true;
        buf.append(f);
      }
    }
  }

  // Returns the deduplicated union, over every group in `groupIds`, of that
  // group's [start, stop] range in `rangeTable`. Used by
  // convert_Groups_to_Model1Ds/Model2Ds/Solids/Faces/Polylines().
  int[] rangeUnion (int[][] rangeTable, int[] groupIds, int totalCount) {
    boolean[] seen = new boolean[totalCount];
    IntList buf = new IntList();
    for (int i = 0; i < groupIds.length; i++) {
      int OBJ_ID = groupIds[i];
      appendIndicesInRange(rangeTable[OBJ_ID][0], rangeTable[OBJ_ID][1], seen, buf);
    }
    return buf.array();
  }

  // Appends the id of every group in `rangeTable` whose range contains `f`.
  void appendGroupsContaining (int[][] rangeTable, int f, boolean[] seen, IntList buf) {
    for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {
      if ((rangeTable[OBJ_ID][0] <= f) && (f <= rangeTable[OBJ_ID][1])) {
        if (!seen[OBJ_ID]) {
          seen[OBJ_ID] = true;
          buf.append(OBJ_ID);
        }
      }
    }
  }

  // Returns the deduplicated ids of every group in `rangeTable` whose range
  // contains at least one of `sourceIds`. Used by
  // convert_Model1Ds_to_Groups, convert_Model2Ds_to_Groups,
  // convert_Solids_to_Groups, convert_Faces_to_Groups, and
  // convert_Polylines_to_Groups.
  int[] groupsContaining (int[][] rangeTable, int[] sourceIds) {
    boolean[] seen = new boolean[allGroups.num];
    IntList buf = new IntList();
    for (int i = 0; i < sourceIds.length; i++) {
      appendGroupsContaining(rangeTable, sourceIds[i], seen, buf);
    }
    return buf.array();
  }

  // For a single vertex, scans `nodeTable` (allFaces.nodes /
  // allPolylines.nodes) in ascending order for objects that reference it,
  // and for each match appends every group in `rangeTable` whose range
  // contains that object's index. Used by convert_Vertices_to_Groups(),
  // which calls this once per vertex (for Faces, then for Polylines) to
  // preserve the original method's per-vertex traversal order exactly.
  void appendGroupsContainingVertex (int[][] nodeTable, int[][] rangeTable, int vNo, boolean[] seen, IntList buf) {
    for (int f = 0; f < nodeTable.length; f++) {
      for (int j = 0; j < nodeTable[f].length; j++) {
        if (nodeTable[f][j] == vNo) {
          appendGroupsContaining(rangeTable, f, seen, buf);
        }
      }
    }
  }

  // Appends every vertex id referenced by objects [start, stop] (inclusive)
  // in `nodeTable`. Used by convert_Groups_to_Vertices(), which calls this
  // once per group (for Faces, then for Polylines) to preserve the
  // original method's per-group traversal order exactly.
  void appendNodesOfRange (int[][] nodeTable, int start, int stop, boolean[] seen, IntList buf) {
    for (int f = start; f <= stop; f++) {
      for (int j = 0; j < nodeTable[f].length; j++) {
        int vNo = nodeTable[f][j];
        if (!seen[vNo]) {
          seen[vNo] = true;
          buf.append(vNo);
        }
      }
    }
  }

  // Returns the deduplicated union of every vertex id referenced by the
  // given object ids in `nodeTable`. Used by convert_Faces_to_Vertices()
  // and convert_Polylines_to_Vertices().
  int[] nodesOf (int[][] nodeTable, int[] objectIds) {
    boolean[] seen = new boolean[allPoints.getLength()];
    IntList buf = new IntList();
    for (int i = 0; i < objectIds.length; i++) {
      int f = objectIds[i];
      for (int j = 0; j < nodeTable[f].length; j++) {
        int vNo = nodeTable[f][j];
        if (!seen[vNo]) {
          seen[vNo] = true;
          buf.append(vNo);
        }
      }
    }
    return buf.array();
  }

  // Returns the deduplicated ids of the objects in `nodeTable` that
  // reference at least one of `vertexIds`, preserving the original
  // "for each vertex, scan objects in ascending order" traversal (and
  // therefore ordering) of convert_Vertices_to_Faces()/
  // convert_Vertices_to_Polylines().
  int[] objectsContainingVertices (int[][] nodeTable, int[] vertexIds) {
    boolean[] seen = new boolean[nodeTable.length];
    IntList buf = new IntList();
    for (int i = 0; i < vertexIds.length; i++) {
      int vNo = vertexIds[i];
      for (int f = 0; f < nodeTable.length; f++) {
        if (seen[f]) continue;
        for (int j = 0; j < nodeTable[f].length; j++) {
          if (nodeTable[f][j] == vNo) {
            seen[f] = true;
            buf.append(f);
            break;
          }
        }
      }
    }
    return buf.array();
  }

  int rectTest_vertex (float x, float y, float z, float corner1x, float corner1y, float corner2x, float corner2y) {

    float[] Image_XYZ = WIN3D.calculate_Perspective_Internally(x, y, z);

    if (Image_XYZ[2] > 0) { // it also illuminates undefined Z values whereas negative value passed in the Calculate function.
      if (isInside(Image_XYZ[0], Image_XYZ[1], corner1x, corner1y, corner2x, corner2y)) {
        if (mouseButton == RIGHT) return 1;
      } else {
        if (mouseButton == LEFT) return 0;
      }
    } else {
      if (mouseButton == LEFT) return 0;
    }
    return -1;
  }

  // BoxSelect's own counterpart to rectTest_vertex() just above - same
  // -1 (undecided, keep checking this object's next vertex)/0 (window
  // mode: this vertex alone rules the WHOLE object out)/1 (crossing
  // mode: this vertex alone is enough to rule the whole object in)
  // three-way result, same mouseButton-keyed LEFT=window/RIGHT=crossing
  // convention selectBox()'s own per-category loops already inherit
  // unchanged from selectRect() - but against a plain world-space AABB
  // (isInsideBox(), globalFunctions.pde) instead of a screen-projected
  // rect, so there's no WIN3D.calculate_Perspective_Internally() call
  // and no analogous "behind the camera"/undefined-Z branch to carry
  // over - every point in the scene has a perfectly good x/y/z whether
  // or not it's currently in view, so there's nothing else to gate on
  // the way rectTest_vertex()'s own Image_XYZ[2] > 0 check has to.
  int boxTest_vertex (float x, float y, float z, float corner1x, float corner1y, float corner1z, float corner2x, float corner2y, float corner2z) {
    if (isInsideBox(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z)) {
      if (mouseButton == RIGHT) return 1;
    } else {
      if (mouseButton == LEFT) return 0;
    }
    return -1;
  }

  float[] intersect (float[] ray_pnt, float[] ray_dir) {

    float[] ray_normal = funcs.vec3_unit(ray_dir);

    float[][] hitPoint = new float [this.faceSelection.length][8];

    for (int o = 0; o < this.faceSelection.length; o++) {
      java.util.Arrays.fill(hitPoint[o], FLOAT_undefined);
    }


    for (int o = 0; o < this.faceSelection.length; o++) {

      int f = this.faceSelection[o];

      if (f > 0) {

        int n = allFaces.nodes[f].length;

        if (n > 2) {

          int vsb = allFaces.getVisibility(f);

          if (vsb > 0) {

            float X_intersect = FLOAT_undefined;
            float Y_intersect = FLOAT_undefined;
            float Z_intersect = FLOAT_undefined;
            float dist2intersect = FLOAT_undefined;
            float[] face_norm = {0,0,0};

            boolean InPoly = false;

            if (n == 3) {

              float[] A = allPoints.getPosition(allFaces.nodes[f][0]);
              float[] B = allPoints.getPosition(allFaces.nodes[f][1]);
              float[] C = allPoints.getPosition(allFaces.nodes[f][2]);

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
                tmpFace[j] = allFaces.nodes[f][j];
                G[0] += allPoints.getX(tmpFace[j]) / float(n);
                G[1] += allPoints.getY(tmpFace[j]) / float(n);
                G[2] += allPoints.getZ(tmpFace[j]) / float(n);
              }

              for (int j = 0; j < n; j++) {

                int j_next = (j + 1) % n;

                float[] A = {
                  allPoints.getX(allFaces.nodes[f][j]),
                  allPoints.getY(allFaces.nodes[f][j]),
                  allPoints.getZ(allFaces.nodes[f][j])
                };

                float[] B = {
                  allPoints.getX(allFaces.nodes[f][j_next]),
                  allPoints.getY(allFaces.nodes[f][j_next]),
                  allPoints.getZ(allFaces.nodes[f][j_next])
                };

                float[] AG = funcs.vec3_diff(A, G);
                float[] BG = funcs.vec3_diff(B, G);

                face_norm = funcs.vec3_cross(AG, BG);

                float face_offset = (1.0 / 3.0) * ((A[0] + B[0] + G[0]) * face_norm[0] +
                                                   (A[1] + B[1] + G[1]) * face_norm[1] +
                                                   (A[2] + B[2] + G[2]) * face_norm[2]);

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
              hitPoint[o][0] = X_intersect;
              hitPoint[o][1] = Y_intersect;
              hitPoint[o][2] = Z_intersect;
              hitPoint[o][3] = dist2intersect;
              hitPoint[o][4] = face_norm[0];
              hitPoint[o][5] = face_norm[1];
              hitPoint[o][6] = face_norm[2];
              hitPoint[o][7] = f;
            }

          }
        }
      }
    }

    float[] return_point = {-1, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};

    float pre_dist = FLOAT_undefined;

    for (int o = 0; o < this.faceSelection.length; o++) {

      if (pre_dist > hitPoint[o][3]) {

        pre_dist = hitPoint[o][3];

        return_point[0] = hitPoint[o][7];
        return_point[1] = hitPoint[o][0];
        return_point[2] = hitPoint[o][1];
        return_point[3] = hitPoint[o][2];
        return_point[4] = hitPoint[o][3];
        return_point[5] = hitPoint[o][4];
        return_point[6] = hitPoint[o][5];
        return_point[7] = hitPoint[o][6];

      }

    }

    return return_point;
  }


  boolean update_BoundingBox = true; // internal

  void revise_BoundingBox () {
    this.update_BoundingBox = true;
  }

  // Whether the active currentObjectCategory's own selection array is
  // non-empty - mirrors calculate_BoundingBox()'s own category switch
  // exactly, so it always agrees with what that function would actually
  // measure. Unlike getPivot()'s own origin fallback (that function's
  // own comment - a deliberate, useful default for callers that only
  // need A point), "Dolly to Fit Selection"/"Zoom to Fit Selection"
  // (viewport3D.pde) need a real, non-zero EXTENT to solve for, which an
  // empty selection's collapsed-to-origin bounding box can never give
  // them - so those two check this first and do nothing at all when
  // it's false, rather than inheriting the origin fallback and
  // "fitting" to a single point (which would mean dividing by a
  // zero-sized box, not a sensible fallback to fall back to).
  boolean hasSelection () {
    if (currentObjectCategory == ObjectCategory.CAMERA)    return this.cameraSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.SECTION)   return this.sectionSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.SOLID)     return this.solidSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.VERTEX ||
        currentObjectCategory == ObjectCategory.SOFTVERTEX) return this.vertexSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.FACE)      return this.faceSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.POLYLINE)  return this.polylineSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.GROUP)     return this.groupSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.MODEL2D)   return this.model2DSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.MODEL1D)   return this.model1DSelection.length > 0;
    if (currentObjectCategory == ObjectCategory.TERRAIN)   return this.terrainVertexSelection.length > 0;
    return false;
  }

  void calculate_BoundingBox () {

    this.update_BoundingBox = false;

    int keep_selection_pivotAlignmentX = this.pivotAlignmentX;
    int keep_selection_pivotAlignmentY = this.pivotAlignmentY;
    int keep_selection_pivotAlignmentZ = this.pivotAlignmentZ;

    this.pivotAlignmentX = 0; // apply the centre
    this.pivotAlignmentY = 0; // apply the centre
    this.pivotAlignmentZ = 0; // apply the centre

    int[] theVertices = new int [0];

    if (currentObjectCategory == ObjectCategory.CAMERA) {
      theVertices = this.cameraSelection;
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {
      theVertices = this.sectionSelection;
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {
      theVertices = this.solidSelection;
    }

    if ((currentObjectCategory == ObjectCategory.VERTEX) ||
        (currentObjectCategory == ObjectCategory.SOFTVERTEX)) {

      theVertices = this.vertexSelection;
    }
    if (currentObjectCategory == ObjectCategory.FACE) {
      theVertices = this.get_Face_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.POLYLINE) {
      theVertices = this.get_Polyline_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.GROUP) {
      theVertices = this.get_Group_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.MODEL2D) {
      theVertices = this.model2DSelection;
    }
    if (currentObjectCategory == ObjectCategory.MODEL1D) {
      theVertices = this.model1DSelection;
    }
    if (currentObjectCategory == ObjectCategory.TERRAIN) {
      theVertices = this.terrainVertexSelection;
    }

    float posX = 0;
    float posY = 0;
    float posZ = 0;

    float scaleX = 1;
    float scaleY = 1;
    float scaleZ = 1;

    float rotX = 0;
    float rotY = 0;
    float rotZ = 0;

    if (currentObjectCategory == ObjectCategory.GROUP) {

      if (this.groupSelection.length > 0) {

        // Bounds-checked against allGroups.Pivots.length, the same way
        // every sibling branch above (CAMERA/SECTION/SOLID) already
        // guards against its own selection referencing something that
        // no longer exists (e.g. allGroups.num shrinking - via undo
        // restoring an older state with fewer groups, or any other way
        // a selection can go stale relative to live data) - this
        // branch was simply missing that same guard.
        for (int o = 0; o < this.groupSelection.length; o++) {

          int OBJ_ID = this.groupSelection[o];

          if (OBJ_ID < allGroups.Pivots.length) {
            posX += allGroups.Pivots[OBJ_ID][0] / this.groupSelection.length;
            posY += allGroups.Pivots[OBJ_ID][1] / this.groupSelection.length;
            posZ += allGroups.Pivots[OBJ_ID][2] / this.groupSelection.length;
          }
        }
      }
    }


    for (int i = 0; i < 3; i++) {
      float ratio = 0.5 * i;
      this.BoundingBox[i][0] = posX;
      this.BoundingBox[i][1] = posY;
      this.BoundingBox[i][2] = posZ;

      this.BoundingBox[i][3] = scaleX;
      this.BoundingBox[i][4] = scaleY;
      this.BoundingBox[i][5] = scaleZ;

      this.BoundingBox[i][6] = rotX;
      this.BoundingBox[i][7] = rotY;
      this.BoundingBox[i][8] = rotZ;
    }


    float posX_min = FLOAT_undefined;
    float posY_min = FLOAT_undefined;
    float posZ_min = FLOAT_undefined;

    float posX_max = -FLOAT_undefined;
    float posY_max = -FLOAT_undefined;
    float posZ_max = -FLOAT_undefined;



    for (int q = 0; q < theVertices.length; q++) {

      float x = 0;
      float y = 0;
      float z = 0;

      if (currentObjectCategory == ObjectCategory.CAMERA) {
        int n = theVertices[q];

        if (n < allCameras.num) {

          float Camera_pX = allCameras.get_posX(n);
          float Camera_pY = allCameras.get_posY(n);
          float Camera_pZ = allCameras.get_posZ(n);
          float Camera_pT = allCameras.get_posT(n);
          float Camera_rX = allCameras.get_rotX(n);
          float Camera_rY = allCameras.get_rotY(n);
          float Camera_rZ = allCameras.get_rotZ(n);
          float Camera_rT = allCameras.get_rotT(n);
          float Camera_zoom = allCameras.get_zoom(n);
          int   Camera_type = allCameras.get_type(n);

          float[][] ImageVertex = allCameras.getCorners(Camera_type, Camera_pX, Camera_pY, Camera_pZ, Camera_pT, Camera_rX, Camera_rY, Camera_rZ, Camera_rT, Camera_zoom);

          // the first vertex is the Camera point
          x = ImageVertex[0][0];
          y = ImageVertex[0][1];
          z = ImageVertex[0][2];
        }
      }

      if (currentObjectCategory == ObjectCategory.SECTION) {
        int n = theVertices[q];

        if (n < allSections.num) {

          float Section_X = allSections.getX(n);
          float Section_Y = allSections.getY(n);
          float Section_Z = allSections.getZ(n);
          float Section_RotX = allSections.getRotX(n);
          float Section_RotY = allSections.getRotY(n);
          float Section_RotZ = allSections.getRotZ(n);

          // The world-space center of the section's own bounding box -
          // getCorners() used to return this as a dedicated index-0
          // "center" row; now that it returns only the n real polygon
          // corners (sections.pde's own getCorners() comment - this is
          // what makes a section's rendered/exported/picked geometry
          // the actual n-gon instead of its bounding rectangle), that
          // center is computed directly here instead.
          float[] box = allSections.sectionBoundingBox(allSections.getCornersXY(n));
          float[] centerWorld = arbitrarySection_pointLocalToWorld(box[0], box[1], 0, Section_RotX, Section_RotY, Section_RotZ, Section_X, Section_Y, Section_Z);

          x = centerWorld[0];
          y = centerWorld[1];
          z = centerWorld[2];
        }
      }

      if (currentObjectCategory == ObjectCategory.SOLID) {
        int n = theVertices[q];

        if (n < allSolids.DEF.length) {

          // getCorners()'s own q==0 corner (the one calculate_BoundingBox()
          // actually uses here) is, for every power/scale/rotation/value
          // combination, always exactly the Solid's own raw position -
          // every q-dependent term getCorners() computes is multiplied by
          // qx/qy/qz, which are themselves 0 at q==0 (see its own "if (q
          // != 0)" guard), so the whole power-normalize/scale/rotate
          // pipeline collapses to 0 before Solid_posX/Y/Z is added back in
          // at the very end - confirmed directly against the real
          // compiled app across several power/scale/rotation
          // combinations, not just reasoned through. getCorners() itself
          // still computes this.numdisplayAllDegree (16) OTHER corners
          // nobody here ever reads, each with several pow()/trig calls
          // for the superellipse normalization - reading the position
          // directly skips all of that for every selected Solid.
          x = allSolids.get_posX(n);
          y = allSolids.get_posY(n);
          z = allSolids.get_posZ(n);
        }
      }


      if ((currentObjectCategory == ObjectCategory.GROUP) ||
          (currentObjectCategory == ObjectCategory.FACE) ||
          (currentObjectCategory == ObjectCategory.POLYLINE) ||
          (currentObjectCategory == ObjectCategory.VERTEX) ||
          (currentObjectCategory == ObjectCategory.SOFTVERTEX)) {

        int n = theVertices[q];

        x = allPoints.getX(n);
        y = allPoints.getY(n);
        z = allPoints.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.MODEL2D) {
        int n = theVertices[q];

        x = allModel2Ds.getX(n);
        y = allModel2Ds.getY(n);
        z = allModel2Ds.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.MODEL1D) {
        int n = theVertices[q];

        x = allModel1Ds.getX(n);
        y = allModel1Ds.getY(n);
        z = allModel1Ds.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.TERRAIN) {
        int n = theVertices[q];

        int OBJ_ID = n;

        int the_i = OBJ_ID / Terrain.columnCount;
        int the_j = OBJ_ID % Terrain.columnCount;

        x = Terrain.Mesh[the_i][the_j][0];
        y = Terrain.Mesh[the_i][the_j][1];
        z = Terrain.Mesh[the_i][the_j][2];

      }




      float[] A = this.translateOutside_ReferencePivot(x, y, z);

      x = A[0];
      y = A[1];
      z = A[2];


      if (posX_min > x) posX_min = x;
      if (posY_min > y) posY_min = y;
      if (posZ_min > z) posZ_min = z;

      if (posX_max < x) posX_max = x;
      if (posY_max < y) posY_max = y;
      if (posZ_max < z) posZ_max = z;
    }

    if (is_defined(posX_min) &&
        is_defined(posY_min) &&
        is_defined(posZ_min) &&
        is_defined(-posX_max) &&
        is_defined(-posY_max) &&
        is_defined(-posZ_max)) {

      float dx = posX;
      float dy = posY;
      float dz = posZ;

      posX_min += dx;
      posY_min += dy;
      posZ_min += dz;

      posX_max += dx;
      posY_max += dy;
      posZ_max += dz;

      for (int i = 0; i < 3; i++) {
        float ratio = 0.5 * i;
        this.BoundingBox[i][0] = (1 - ratio) * posX_min + ratio * posX_max;
        this.BoundingBox[i][1] = (1 - ratio) * posY_min + ratio * posY_max;
        this.BoundingBox[i][2] = (1 - ratio) * posZ_min + ratio * posZ_max;

        this.BoundingBox[i][3] = scaleX;
        this.BoundingBox[i][4] = scaleY;
        this.BoundingBox[i][5] = scaleZ;

        this.BoundingBox[i][6] = rotX;
        this.BoundingBox[i][7] = rotY;
        this.BoundingBox[i][8] = rotZ;
      }
    }



    this.pivotAlignmentX = keep_selection_pivotAlignmentX;
    this.pivotAlignmentY = keep_selection_pivotAlignmentY;
    this.pivotAlignmentZ = keep_selection_pivotAlignmentZ;
  }



  // calculate_BoundingBox()'s own sibling: every selected vertex's real
  // world-space position, instead of the 8 synthetic corners its own
  // min/max collapses them into. Added for viewport3D.pde's fit-
  // selection commands (dollyToFitSelection()/zoomToFitSelection()),
  // which used to solve their camera fit against those 8 AABB corners -
  // fine for a box-shaped selection, but for anything with a curved or
  // non-rectangular footprint (a round mound, say) none of those 8
  // corners is an actual point on the selected geometry: they're
  // independent per-axis min/max combinations, which can land well
  // outside the real silhouette and demand a far more extreme camera
  // move than the real geometry ever needed. Fitting against the real
  // vertices instead can only ask for an equal or tighter fit.
  //
  // Deliberately NOT folded into calculate_BoundingBox() itself to keep
  // this a pure, side-effect-free query: the category switch below is a
  // straight copy of that function's own per-vertex loop (keep both in
  // sync if that category list ever changes), but where that original
  // temporarily overwrites this.BoundingBox[*] with an identity-scale/
  // zero-rotation reference frame while it loops (see its own lines
  // right before "float posX_min" and inside the loop's own
  // translateOutside_ReferencePivot() call), this copy saves the real
  // BoundingBox first and restores it afterward, so calling this never
  // corrupts whatever calculate_BoundingBox() last established there -
  // callers can call this before or after calculate_BoundingBox() in
  // any order and get the same answer either way.
  float[][] get_SelectedWorldVertices () {

    int[] theVertices = new int [0];

    if (currentObjectCategory == ObjectCategory.CAMERA) {
      theVertices = this.cameraSelection;
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {
      theVertices = this.sectionSelection;
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {
      theVertices = this.solidSelection;
    }

    if ((currentObjectCategory == ObjectCategory.VERTEX) ||
        (currentObjectCategory == ObjectCategory.SOFTVERTEX)) {

      theVertices = this.vertexSelection;
    }
    if (currentObjectCategory == ObjectCategory.FACE) {
      theVertices = this.get_Face_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.POLYLINE) {
      theVertices = this.get_Polyline_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.GROUP) {
      theVertices = this.get_Group_Vertices();
    }
    if (currentObjectCategory == ObjectCategory.MODEL2D) {
      theVertices = this.model2DSelection;
    }
    if (currentObjectCategory == ObjectCategory.MODEL1D) {
      theVertices = this.model1DSelection;
    }
    if (currentObjectCategory == ObjectCategory.TERRAIN) {
      theVertices = this.terrainVertexSelection;
    }

    float[][] result = new float[theVertices.length][3];
    if (theVertices.length == 0) return result;

    float posX = 0;
    float posY = 0;
    float posZ = 0;

    if (currentObjectCategory == ObjectCategory.GROUP) {

      if (this.groupSelection.length > 0) {

        for (int o = 0; o < this.groupSelection.length; o++) {

          int OBJ_ID = this.groupSelection[o];

          if (OBJ_ID < allGroups.Pivots.length) {
            posX += allGroups.Pivots[OBJ_ID][0] / this.groupSelection.length;
            posY += allGroups.Pivots[OBJ_ID][1] / this.groupSelection.length;
            posZ += allGroups.Pivots[OBJ_ID][2] / this.groupSelection.length;
          }
        }
      }
    }

    int keep_selection_pivotAlignmentX = this.pivotAlignmentX;
    int keep_selection_pivotAlignmentY = this.pivotAlignmentY;
    int keep_selection_pivotAlignmentZ = this.pivotAlignmentZ;

    this.pivotAlignmentX = 0; // apply the centre - matches calculate_BoundingBox()'s own forcing of this below
    this.pivotAlignmentY = 0;
    this.pivotAlignmentZ = 0;

    float[][] keep_BoundingBox = new float[3][9];
    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 9; j++) {
        keep_BoundingBox[i][j] = this.BoundingBox[i][j];
      }
    }

    for (int i = 0; i < 3; i++) {
      this.BoundingBox[i][0] = posX;
      this.BoundingBox[i][1] = posY;
      this.BoundingBox[i][2] = posZ;

      this.BoundingBox[i][3] = 1;
      this.BoundingBox[i][4] = 1;
      this.BoundingBox[i][5] = 1;

      this.BoundingBox[i][6] = 0;
      this.BoundingBox[i][7] = 0;
      this.BoundingBox[i][8] = 0;
    }

    for (int q = 0; q < theVertices.length; q++) {

      float x = 0;
      float y = 0;
      float z = 0;

      if (currentObjectCategory == ObjectCategory.CAMERA) {
        int n = theVertices[q];

        if (n < allCameras.num) {

          float Camera_pX = allCameras.get_posX(n);
          float Camera_pY = allCameras.get_posY(n);
          float Camera_pZ = allCameras.get_posZ(n);
          float Camera_pT = allCameras.get_posT(n);
          float Camera_rX = allCameras.get_rotX(n);
          float Camera_rY = allCameras.get_rotY(n);
          float Camera_rZ = allCameras.get_rotZ(n);
          float Camera_rT = allCameras.get_rotT(n);
          float Camera_zoom = allCameras.get_zoom(n);
          int   Camera_type = allCameras.get_type(n);

          float[][] ImageVertex = allCameras.getCorners(Camera_type, Camera_pX, Camera_pY, Camera_pZ, Camera_pT, Camera_rX, Camera_rY, Camera_rZ, Camera_rT, Camera_zoom);

          x = ImageVertex[0][0];
          y = ImageVertex[0][1];
          z = ImageVertex[0][2];
        }
      }

      if (currentObjectCategory == ObjectCategory.SECTION) {
        int n = theVertices[q];

        if (n < allSections.num) {

          float Section_X = allSections.getX(n);
          float Section_Y = allSections.getY(n);
          float Section_Z = allSections.getZ(n);
          float Section_RotX = allSections.getRotX(n);
          float Section_RotY = allSections.getRotY(n);
          float Section_RotZ = allSections.getRotZ(n);

          float[] box = allSections.sectionBoundingBox(allSections.getCornersXY(n));
          float[] centerWorld = arbitrarySection_pointLocalToWorld(box[0], box[1], 0, Section_RotX, Section_RotY, Section_RotZ, Section_X, Section_Y, Section_Z);

          x = centerWorld[0];
          y = centerWorld[1];
          z = centerWorld[2];
        }
      }

      if (currentObjectCategory == ObjectCategory.SOLID) {
        int n = theVertices[q];

        if (n < allSolids.DEF.length) {

          x = allSolids.get_posX(n);
          y = allSolids.get_posY(n);
          z = allSolids.get_posZ(n);
        }
      }


      if ((currentObjectCategory == ObjectCategory.GROUP) ||
          (currentObjectCategory == ObjectCategory.FACE) ||
          (currentObjectCategory == ObjectCategory.POLYLINE) ||
          (currentObjectCategory == ObjectCategory.VERTEX) ||
          (currentObjectCategory == ObjectCategory.SOFTVERTEX)) {

        int n = theVertices[q];

        x = allPoints.getX(n);
        y = allPoints.getY(n);
        z = allPoints.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.MODEL2D) {
        int n = theVertices[q];

        x = allModel2Ds.getX(n);
        y = allModel2Ds.getY(n);
        z = allModel2Ds.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.MODEL1D) {
        int n = theVertices[q];

        x = allModel1Ds.getX(n);
        y = allModel1Ds.getY(n);
        z = allModel1Ds.getZ(n);
      }
      if (currentObjectCategory == ObjectCategory.TERRAIN) {
        int n = theVertices[q];

        int OBJ_ID = n;

        int the_i = OBJ_ID / Terrain.columnCount;
        int the_j = OBJ_ID % Terrain.columnCount;

        x = Terrain.Mesh[the_i][the_j][0];
        y = Terrain.Mesh[the_i][the_j][1];
        z = Terrain.Mesh[the_i][the_j][2];
      }

      float[] A = this.translateOutside_ReferencePivot(x, y, z);

      // translateOutside_ReferencePivot() just subtracted (posX,posY,posZ)
      // (the reference frame this.BoundingBox[*] was set to right above -
      // identity scale/rotation, so that call is a plain subtraction here)
      // - add it back so this returns real, final world-space positions,
      // matching how calculate_BoundingBox() adds that same dx/dy/dz back
      // to posX_min/posX_max (etc) after its own, equivalent loop.
      result[q][0] = A[0] + posX;
      result[q][1] = A[1] + posY;
      result[q][2] = A[2] + posZ;
    }

    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 9; j++) {
        this.BoundingBox[i][j] = keep_BoundingBox[i][j];
      }
    }

    this.pivotAlignmentX = keep_selection_pivotAlignmentX;
    this.pivotAlignmentY = keep_selection_pivotAlignmentY;
    this.pivotAlignmentZ = keep_selection_pivotAlignmentZ;

    return result;
  }



  void save_current_BoundingBox () {

    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 9; j++) {
        saved_BoundingBox[i][j] = this.BoundingBox[i][j];
      }
    }

    saved_pivotAlignmentX = this.pivotAlignmentX;
    saved_pivotAlignmentY = this.pivotAlignmentY;
    saved_pivotAlignmentZ = this.pivotAlignmentZ;
  }


  void apply_saved_BoundingBox () {

    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 9; j++) {
        this.BoundingBox[i][j] = saved_BoundingBox[i][j];
      }
    }

    this.pivotAlignmentX = saved_pivotAlignmentX;
    this.pivotAlignmentY = saved_pivotAlignmentY;
    this.pivotAlignmentZ = saved_pivotAlignmentZ;
  }


  void apply_origin_ReferenceBox () {

    for (int i = 0; i < 3; i++) {
      this.BoundingBox[i][0] = 0;
      this.BoundingBox[i][1] = 0;
      this.BoundingBox[i][2] = 0;
      this.BoundingBox[i][3] = 1;
      this.BoundingBox[i][4] = 1;
      this.BoundingBox[i][5] = 1;
      this.BoundingBox[i][6] = 0;
      this.BoundingBox[i][7] = 0;
      this.BoundingBox[i][8] = 0;
    }

    //this.pivotAlignmentX = 0;
    //this.pivotAlignmentY = 0;
    //this.pivotAlignmentZ = 0;
  }




  void reset_selectedRefValues () {

    this.position = 0;
    this.rotation = 0;
    this.scale = 0;
  }




  float[] translateInside_ReferencePivot (float a, float b, float c) {


    float rotX = this.BoundingBox[1 + this.pivotAlignmentX][6];
    float rotY = this.BoundingBox[1 + this.pivotAlignmentY][7];
    float rotZ = this.BoundingBox[1 + this.pivotAlignmentZ][8];

    float y1 = b * funcs.cos_ang(rotX) - c * funcs.sin_ang(rotX);
    float z1 = b * funcs.sin_ang(rotX) + c * funcs.cos_ang(rotX);
    float x1 = a;

    a = x1;
    b = y1;
    c = z1;

    float z2 = c * funcs.cos_ang(rotY) - a * funcs.sin_ang(rotY);
    float x2 = c * funcs.sin_ang(rotY) + a * funcs.cos_ang(rotY);
    float y2 = b;

    a = x2;
    b = y2;
    c = z2;

    float x = a * funcs.cos_ang(rotZ) - b * funcs.sin_ang(rotZ);
    float y = a * funcs.sin_ang(rotZ) + b * funcs.cos_ang(rotZ);
    float z = c;

    x *= this.BoundingBox[1 + this.pivotAlignmentX][3];
    y *= this.BoundingBox[1 + this.pivotAlignmentY][4];
    z *= this.BoundingBox[1 + this.pivotAlignmentZ][5];

    x += this.BoundingBox[1 + this.pivotAlignmentX][0];
    y += this.BoundingBox[1 + this.pivotAlignmentY][1];
    z += this.BoundingBox[1 + this.pivotAlignmentZ][2];

    float[] return_array = {
      x, y, z
    };

    return return_array;
  }



  float[] translateOutside_ReferencePivot (float a, float b, float c) {

    a -= this.BoundingBox[1 + this.pivotAlignmentX][0];
    b -= this.BoundingBox[1 + this.pivotAlignmentY][1];
    c -= this.BoundingBox[1 + this.pivotAlignmentZ][2];

    a /= this.BoundingBox[1 + this.pivotAlignmentX][3];
    b /= this.BoundingBox[1 + this.pivotAlignmentY][4];
    c /= this.BoundingBox[1 + this.pivotAlignmentZ][5];



    float rotX = this.BoundingBox[1 + this.pivotAlignmentX][6];
    float rotY = this.BoundingBox[1 + this.pivotAlignmentY][7];
    float rotZ = this.BoundingBox[1 + this.pivotAlignmentZ][8];

    float x1 = a * funcs.cos_ang(-rotZ) - b * funcs.sin_ang(-rotZ);
    float y1 = a * funcs.sin_ang(-rotZ) + b * funcs.cos_ang(-rotZ);
    float z1 = c;

    a = x1;
    b = y1;
    c = z1;

    float z2 = c * funcs.cos_ang(-rotY) - a * funcs.sin_ang(-rotY);
    float x2 = c * funcs.sin_ang(-rotY) + a * funcs.cos_ang(-rotY);
    float y2 = b;

    a = x2;
    b = y2;
    c = z2;

    float y = b * funcs.cos_ang(-rotX) - c * funcs.sin_ang(-rotX);
    float z = b * funcs.sin_ang(-rotX) + c * funcs.cos_ang(-rotX);
    float x = a;


    float[] return_array = {
      x, y, z
    };

    return return_array;
  }




  // Reads whatever calculate_BoundingBox() last wrote into this.BoundingBox
  // for the active currentObjectCategory - it does not itself check
  // whether that category's own selection array is empty. When it is,
  // calculate_BoundingBox()'s own posX/posY/posZ default of (0,0,0)
  // survives untouched (its vertex min/max pass only overwrites
  // BoundingBox when is_defined() sees real vertices to measure), so
  // getPivot() quietly returns world origin rather than, say, raising
  // an error or returning the previous selection's stale pivot. This is
  // by design, not a bug to guard against: WIN3D's own
  // look_3DViewport_towards_Selection()/rotateZ_3DViewport_around_Selection()/
  // rotateXY_3DViewport_around_Selection()/move_3DViewport_towards_Selection()
  // (viewport3D.pde) all call this as their one shared pivot source, and
  // all four lean on exactly this fallback to give "Look at Selection"
  // (key 5), arrow-key orbit, and dolly a sensible, predictable target -
  // the world origin - whenever nothing happens to be selected, instead
  // of doing nothing or acting on a leftover selection from before.
  float[] getPivot () {

    float posX = this.BoundingBox[1][0];
    float posY = this.BoundingBox[1][1];
    float posZ = this.BoundingBox[1][2];

    float x = this.BoundingBox[1 + this.pivotAlignmentX][0];
    float y = this.BoundingBox[1 + this.pivotAlignmentY][1];
    float z = this.BoundingBox[1 + this.pivotAlignmentZ][2];

    {
      int keep_selection_pivotAlignmentX = this.pivotAlignmentX;
      int keep_selection_pivotAlignmentY = this.pivotAlignmentY;
      int keep_selection_pivotAlignmentZ = this.pivotAlignmentZ;

      this.pivotAlignmentX = 0; // apply the centre
      this.pivotAlignmentY = 0; // apply the centre
      this.pivotAlignmentZ = 0; // apply the centre

      float[] A = this.translateInside_ReferencePivot(x - posX, y - posY, z - posZ);

      x = A[0];
      y = A[1];
      z = A[2];

      this.pivotAlignmentX = keep_selection_pivotAlignmentX;
      this.pivotAlignmentY = keep_selection_pivotAlignmentY;
      this.pivotAlignmentZ = keep_selection_pivotAlignmentZ;
    }

    float[] return_array = {
      x, y, z
    };

    return return_array;
  }

  // Returns {minX,minY,minZ,maxX,maxY,maxZ} for the given vertex ids -
  // the bounding box skewVertices_Selection()/twistVertices_Selection()
  // pivot off of (Modify3D), and the same box their overlay gizmo draws
  // (Overlay3D). Kept as ONE shared source on purpose, so the preview
  // can never silently drift from what the modifier actually pivots
  // around - the softSelection/softSelectionFalloff clamp bug fixed
  // earlier this session was exactly this kind of drift between two
  // things meant to stay in lockstep. Returns all-zero extents for an
  // empty id array (the caller decides what "empty" means to it).
  float[] vertexIdsExtents (int[] ids) {
    float minX = 0, maxX = 0, minY = 0, maxY = 0, minZ = 0, maxZ = 0;
    for (int o = 0; o < ids.length; o++) {
      int vNo = ids[o];
      float x = allPoints.getX(vNo);
      float y = allPoints.getY(vNo);
      float z = allPoints.getZ(vNo);
      if (o == 0) {
        minX = x; maxX = x;
        minY = y; maxY = y;
        minZ = z; maxZ = z;
      } else {
        minX = min(minX, x); maxX = max(maxX, x);
        minY = min(minY, y); maxY = max(maxY, y);
        minZ = min(minZ, z); maxZ = max(maxZ, z);
      }
    }
    return new float[]{ minX, minY, minZ, maxX, maxY, maxZ };
  }

  void selectPick (float[] RxP) {

    if (addNewSelectionToPreviousSelection == 0) this.deselectAll();

    if (RxP[0] < 0) { // hit nothing: leave the (just-cleared) selection as is
      selection_changed();
      return;
    }

    // Every branch below this point shares one root cause, found while
    // fixing the GROUP case above: a right click's RxP always comes from
    // Terrain.intersect(...) (a land-cell index), regardless of
    // currentObjectCategory - so for any category other than TERRAIN
    // itself, RxP[0] is not an index into that category's own collection
    // at all. Previously nothing validated OBJ_ID against the
    // collection's actual size before handing it to toggleSelection(...),
    // so a right click with, say, currentObjectCategory == FACE could add
    // an arbitrary, often out-of-range index to faceSelection - crashing
    // one frame later in calculate_BoundingBox() (get_Face_Vertices(),
    // specifically) the same way the GROUP case did. Each branch now
    // checks OBJ_ID is actually within its collection's bounds first.

    if (currentObjectCategory == ObjectCategory.TERRAIN) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < Terrain.rowCount * Terrain.columnCount)) {
        this.terrainVertexSelection = toggleSelection(this.terrainVertexSelection, OBJ_ID);
      }
    }


    if (currentObjectCategory == ObjectCategory.MODEL1D) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allModel1Ds.num)) {
        this.model1DSelection = toggleSelection(this.model1DSelection, OBJ_ID);
      }
    }


    if (currentObjectCategory == ObjectCategory.MODEL2D) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allModel2Ds.num)) {
        this.model2DSelection = toggleSelection(this.model2DSelection, OBJ_ID);
      }
    }


    if (currentObjectCategory == ObjectCategory.GROUP) {

      int f = int(RxP[0]);

      // -1, not 0: OBJ_ID must mean "no group actually contains face f"
      // when the loop below never matches (including when allGroups.num
      // is 0, e.g. a right click on an empty, fresh scene - RxP[0] is
      // still >= 0 there since Terrain.intersect, used for right clicks,
      // always "hits" the terrain itself). A 0 default here used to
      // select group 0 regardless of whether group 0 (or any group at
      // all) existed, which crashed calculate_BoundingBox() the next
      // time WIN3D.draw() ran: it reads allGroups.Pivots[OBJ_ID] for
      // every id in groupSelection without checking allGroups.num first.
      int OBJ_ID = -1;

      for (int i = 0; i < allGroups.num; i++) {
        if ((allGroups.Faces[i][0] <= f) && (f <= allGroups.Faces[i][1])) {
          OBJ_ID = i;
          break;
        }
      }

      if (OBJ_ID >= 0) {
        this.groupSelection = toggleSelection(this.groupSelection, OBJ_ID);
      }
    }

    if (currentObjectCategory == ObjectCategory.FACE) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allFaces.nodes.length)) {
        this.faceSelection = toggleSelection(this.faceSelection, OBJ_ID);
      }
    }

    if (currentObjectCategory == ObjectCategory.POLYLINE) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allPolylines.nodes.length)) {
        this.polylineSelection = toggleSelection(this.polylineSelection, OBJ_ID);
      }
    }


    if (currentObjectCategory == ObjectCategory.VERTEX) {

      int f = int(RxP[0]);

      // f indexes allFaces.nodes[f] below, so it needs the same bounds
      // check as every other branch here - without it, a right click
      // (f is a land-cell index from Terrain.intersect, not a face
      // index) throws directly on allFaces.nodes[f] rather than
      // reaching toggleSelection(...) at all.
      if ((f >= 0) && (f < allFaces.nodes.length)) {

        int OBJ_ID = 0;
        float min_dist = FLOAT_undefined;

        for (int j = 0; j < allFaces.nodes[f].length; j++) {
          int vNo = allFaces.nodes[f][j];

          float x = allPoints.getX(vNo);
          float y = allPoints.getY(vNo);
          float z = allPoints.getZ(vNo);

          float now_dist = dist(x, y, z, RxP[1], RxP[2], RxP[3]);

          if (min_dist > now_dist) {
            min_dist = now_dist;
            OBJ_ID = vNo;
          }
        }


        this.vertexSelection = toggleSelection(this.vertexSelection, OBJ_ID);
      }
    }



    if (currentObjectCategory == ObjectCategory.SOLID) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allSolids.DEF.length)) {
        this.solidSelection = toggleSelection(this.solidSelection, OBJ_ID);
      }
    }



    if (currentObjectCategory == ObjectCategory.SECTION) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allSections.num)) {
        this.sectionSelection = toggleSelection(this.sectionSelection, OBJ_ID);
      }
    }

    if (currentObjectCategory == ObjectCategory.CAMERA) {

      int OBJ_ID = int(RxP[0]);

      if ((OBJ_ID >= 0) && (OBJ_ID < allCameras.num)) {
        this.cameraSelection = toggleSelection(this.cameraSelection, OBJ_ID);
      }
    }


    selection_changed();
  }


  void selectRect (float corner1x, float corner1y, float corner2x, float corner2y) {

    if (addNewSelectionToPreviousSelection == 0) this.deselectAll();


    if (currentObjectCategory == ObjectCategory.TERRAIN) {

      for (int OBJ_ID = 0; OBJ_ID < Terrain.rowCount * Terrain.columnCount; OBJ_ID++) {

        int i = OBJ_ID / Terrain.columnCount;
        int j = OBJ_ID % Terrain.columnCount;

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        for (int k = 0; k < 1; k++) { // just a loop to make those break commands relevant!

          float x = Terrain.Mesh[i][j][0] * overallScale;
          float y = Terrain.Mesh[i][j][1] * overallScale;
          float z = Terrain.Mesh[i][j][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }
        }



        if (include_OBJ_in_newSelection == 1) {

          this.terrainVertexSelection = toggleSelection(this.terrainVertexSelection, OBJ_ID);
        }
      }
    }



    if (currentObjectCategory == ObjectCategory.MODEL1D) {

      // allModel1Ds.Faces/Vertices (model1Ds.pde) are populated only
      // inside Model1Ds.draw(int), a render-time cache build - never at
      // object creation. In the live interactive app this never
      // surfaces, since draw() always runs at least once every frame
      // before any mouse-driven RectSelect could happen, but it was a
      // real, reachable NullPointerException from any headless/scripted
      // context (a .svs script, USER=AUTO RUN=script.svs, or a JUnit
      // test) that creates a Model1D and RectSelects it in this category
      // without an intervening frame. Lazily building the cache here,
      // the same way the next normal frame would, makes this path
      // behave identically to the always-rendered-first interactive one.
      if (allModel1Ds.Faces == null) allModel1Ds.draw(0);

      for (int OBJ_ID = 0; OBJ_ID < allModel1Ds.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allModel1Ds.Faces[f].length; j++) {

          int vNo = allModel1Ds.Faces[f][j];

          float x = allModel1Ds.Vertices[vNo][0] * overallScale;
          float y = allModel1Ds.Vertices[vNo][1] * overallScale;
          float z = allModel1Ds.Vertices[vNo][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }


        if (include_OBJ_in_newSelection == 1) {

          this.model1DSelection = toggleSelection(this.model1DSelection, OBJ_ID);
        }
      }
    }



    if (currentObjectCategory == ObjectCategory.GROUP) {

      for (int OBJ_ID = 0; OBJ_ID < allGroups.num; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (allGroups.getStart_Face(OBJ_ID) <= allGroups.getStop_Face(OBJ_ID)) {

          if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
          if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

          for (int f = allGroups.getStart_Face(OBJ_ID); f <= allGroups.getStop_Face(OBJ_ID); f++) {
            if ((0 <= f) && (f < allFaces.nodes.length)) {

              for (int j = 0; j < allFaces.nodes[f].length; j++) {
                int vNo = allFaces.nodes[f][j];

                float x = allPoints.getX(vNo) * overallScale;
                float y = allPoints.getY(vNo) * overallScale;
                float z = allPoints.getZ(vNo) * overallScale;

                int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
                if (decision != -1) {
                  include_OBJ_in_newSelection = decision;
                  break_loops = 1;
                }

                if (break_loops == 1) break;
              }

              if (break_loops == 1) break;
            }
          }
        }

        if (allGroups.getStart_Polyline(OBJ_ID) <= allGroups.getStop_Polyline(OBJ_ID)) {

          if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
          if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

          for (int f = allGroups.getStart_Polyline(OBJ_ID); f <= allGroups.getStop_Polyline(OBJ_ID); f++) {
            if ((0 <= f) && (f < allPolylines.nodes.length)) {

              for (int j = 0; j < allPolylines.nodes[f].length; j++) {
                int vNo = allPolylines.nodes[f][j];

                float x = allPoints.getX(vNo) * overallScale;
                float y = allPoints.getY(vNo) * overallScale;
                float z = allPoints.getZ(vNo) * overallScale;

                int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
                if (decision != -1) {
                  include_OBJ_in_newSelection = decision;
                  break_loops = 1;
                }

                if (break_loops == 1) break;
              }

              if (break_loops == 1) break;
            }
          }
        }

        if (include_OBJ_in_newSelection == 1) {

          this.groupSelection = toggleSelection(this.groupSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.FACE) {

      for (int OBJ_ID = 0; OBJ_ID < allFaces.nodes.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        for (int j = 0; j < allFaces.nodes[OBJ_ID].length; j++) {
          int vNo = allFaces.nodes[OBJ_ID][j];

          float x = allPoints.getX(vNo) * overallScale;
          float y = allPoints.getY(vNo) * overallScale;
          float z = allPoints.getZ(vNo) * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
          }

          if (break_loops == 1) break;
        }



        if (include_OBJ_in_newSelection == 1) {

          this.faceSelection = toggleSelection(this.faceSelection, OBJ_ID);
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.POLYLINE) {

      for (int OBJ_ID = 0; OBJ_ID < allPolylines.nodes.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        for (int j = 0; j < allPolylines.nodes[OBJ_ID].length; j++) {
          int vNo = allPolylines.nodes[OBJ_ID][j];

          float x = allPoints.getX(vNo) * overallScale;
          float y = allPoints.getY(vNo) * overallScale;
          float z = allPoints.getZ(vNo) * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
          }

          if (break_loops == 1) break;
        }



        if (include_OBJ_in_newSelection == 1) {

          this.polylineSelection = toggleSelection(this.polylineSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.VERTEX) {

      for (int OBJ_ID = 0; OBJ_ID < allPoints.getLength(); OBJ_ID++) {

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        float x = allPoints.getX(OBJ_ID) * overallScale;
        float y = allPoints.getY(OBJ_ID) * overallScale;
        float z = allPoints.getZ(OBJ_ID) * overallScale;

        int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
        if (decision != -1) {
          include_OBJ_in_newSelection = decision;
        }


        if (include_OBJ_in_newSelection == 1) {

          this.vertexSelection = toggleSelection(this.vertexSelection, OBJ_ID);
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.MODEL2D) {

      for (int f = 0; f < allModel2Ds.Faces.length; f++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int OBJ_ID = f / allModel2Ds.num_visualFaces;

        for (int j = 0; j < allModel2Ds.Faces[f].length; j++) {

          int vNo = allModel2Ds.Faces[f][j];

          float x = allModel2Ds.Vertices[vNo][0] * overallScale;
          float y = allModel2Ds.Vertices[vNo][1] * overallScale;
          float z = allModel2Ds.Vertices[vNo][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }


        if (include_OBJ_in_newSelection == 1) {

          int previousCount = this.model2DSelection.length;
          this.model2DSelection = toggleSelection(this.model2DSelection, OBJ_ID);

          if (this.model2DSelection.length > previousCount) {
            // skip the same object's drawn faces
            f += allModel2Ds.num_visualFaces - (f % allModel2Ds.num_visualFaces) - 1;
          }
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {

      for (int f = 0; f < allSolids.Faces.length; f++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int OBJ_ID = f / allSolids.num_visualFaces;

        for (int j = 0; j < allSolids.Faces[f].length; j++) {

          int vNo = allSolids.Faces[f][j];

          float x = allSolids.Vertices[vNo][0] * overallScale;
          float y = allSolids.Vertices[vNo][1] * overallScale;
          float z = allSolids.Vertices[vNo][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }


        if (include_OBJ_in_newSelection == 1) {

          int previousCount = this.solidSelection.length;
          this.solidSelection = toggleSelection(this.solidSelection, OBJ_ID);

          if (this.solidSelection.length > previousCount) {
            // skip the same object's drawn faces
            f += allSolids.num_visualFaces - (f % allSolids.num_visualFaces) - 1;
          }
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {

      for (int OBJ_ID = 0; OBJ_ID < allSections.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allSections.Faces[f].length; j++) {

          int vNo = allSections.Faces[f][j];

          float x = allSections.Vertices[vNo][0] * overallScale;
          float y = allSections.Vertices[vNo][1] * overallScale;
          float z = allSections.Vertices[vNo][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }


        if (include_OBJ_in_newSelection == 1) {

          this.sectionSelection = toggleSelection(this.sectionSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.CAMERA) {

      for (int OBJ_ID = 0; OBJ_ID < allCameras.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allCameras.Faces[f].length; j++) {

          int vNo = allCameras.Faces[f][j];

          float x = allCameras.Vertices[vNo][0] * overallScale;
          float y = allCameras.Vertices[vNo][1] * overallScale;
          float z = allCameras.Vertices[vNo][2] * overallScale;

          int decision = rectTest_vertex(x, y, z, corner1x, corner1y, corner2x, corner2y);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }


        if (include_OBJ_in_newSelection == 1) {

          this.cameraSelection = toggleSelection(this.cameraSelection, OBJ_ID);
        }
      }
    }

    selection_changed();
  }

  // BoxSelect (extraCommands.pde's own __BOXSELECT__) - the world-space
  // AABB counterpart to selectRect() just above: same per-
  // currentObjectCategory dispatch, same per-category vertex sources,
  // same toggleSelection()/addNewSelectionToPreviousSelection() add(1)/
  // subtract(-1)/replace(0) semantics, same mouseButton-keyed LEFT=
  // window ("every vertex must land inside, or the whole object is
  // out")/RIGHT=crossing ("any one vertex landing inside is enough")
  // convention - only boxTest_vertex() (just above) in place of
  // rectTest_vertex() differs, so a typed 3D box picks out objects the
  // exact same way a screen-space drag rectangle already does, just
  // against world coordinates instead of a projection.
  //
  // DELIBERATELY NO GROUP branch, unlike selectRect() - a Group has no
  // geometry of its own, only member ranges in up to 5 other categories
  // (groups.pde's own Start_Face/Start_Polyline/... pairs), and
  // BoxSelect's own FACE/POLYLINE/MODEL1D/MODEL2D/SOLID branches below
  // already pick up every one of those members directly when the box
  // actually reaches them - a Group's own entry would just be a second,
  // redundant way to select the same underlying objects. (selectRect()
  // keeps its own Group branch for a different reason entirely: a
  // Group is the one category whose own members span several of the
  // OTHER loops' arrays, which is exactly why it needs its own special-
  // cased walk there - not a precedent this skips lightly, just a
  // narrower v1 scope BoxSelect didn't need to match.)
  void selectBox (float corner1x, float corner1y, float corner1z, float corner2x, float corner2y, float corner2z) {

    if (addNewSelectionToPreviousSelection == 0) this.deselectAll();


    if (currentObjectCategory == ObjectCategory.TERRAIN) {

      for (int OBJ_ID = 0; OBJ_ID < Terrain.rowCount * Terrain.columnCount; OBJ_ID++) {

        int i = OBJ_ID / Terrain.columnCount;
        int j = OBJ_ID % Terrain.columnCount;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        float x = Terrain.Mesh[i][j][0] * overallScale;
        float y = Terrain.Mesh[i][j][1] * overallScale;
        float z = Terrain.Mesh[i][j][2] * overallScale;

        int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
        if (decision != -1) {
          include_OBJ_in_newSelection = decision;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.terrainVertexSelection = toggleSelection(this.terrainVertexSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.MODEL1D) {

      // Same lazy-build guard as selectRect()'s own MODEL1D branch above
      // (see its comment) - allModel1Ds.Faces/Vertices are only ever
      // populated inside Model1Ds.draw(int), never at creation.
      if (allModel1Ds.Faces == null) allModel1Ds.draw(0);

      for (int OBJ_ID = 0; OBJ_ID < allModel1Ds.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allModel1Ds.Faces[f].length; j++) {

          int vNo = allModel1Ds.Faces[f][j];

          float x = allModel1Ds.Vertices[vNo][0] * overallScale;
          float y = allModel1Ds.Vertices[vNo][1] * overallScale;
          float z = allModel1Ds.Vertices[vNo][2] * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.model1DSelection = toggleSelection(this.model1DSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.FACE) {

      for (int OBJ_ID = 0; OBJ_ID < allFaces.nodes.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        for (int j = 0; j < allFaces.nodes[OBJ_ID].length; j++) {
          int vNo = allFaces.nodes[OBJ_ID][j];

          float x = allPoints.getX(vNo) * overallScale;
          float y = allPoints.getY(vNo) * overallScale;
          float z = allPoints.getZ(vNo) * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.faceSelection = toggleSelection(this.faceSelection, OBJ_ID);
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.POLYLINE) {

      for (int OBJ_ID = 0; OBJ_ID < allPolylines.nodes.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        for (int j = 0; j < allPolylines.nodes[OBJ_ID].length; j++) {
          int vNo = allPolylines.nodes[OBJ_ID][j];

          float x = allPoints.getX(vNo) * overallScale;
          float y = allPoints.getY(vNo) * overallScale;
          float z = allPoints.getZ(vNo) * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.polylineSelection = toggleSelection(this.polylineSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.VERTEX) {

      for (int OBJ_ID = 0; OBJ_ID < allPoints.getLength(); OBJ_ID++) {

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        float x = allPoints.getX(OBJ_ID) * overallScale;
        float y = allPoints.getY(OBJ_ID) * overallScale;
        float z = allPoints.getZ(OBJ_ID) * overallScale;

        int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
        if (decision != -1) {
          include_OBJ_in_newSelection = decision;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.vertexSelection = toggleSelection(this.vertexSelection, OBJ_ID);
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.MODEL2D) {

      for (int f = 0; f < allModel2Ds.Faces.length; f++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int OBJ_ID = f / allModel2Ds.num_visualFaces;

        for (int j = 0; j < allModel2Ds.Faces[f].length; j++) {

          int vNo = allModel2Ds.Faces[f][j];

          float x = allModel2Ds.Vertices[vNo][0] * overallScale;
          float y = allModel2Ds.Vertices[vNo][1] * overallScale;
          float z = allModel2Ds.Vertices[vNo][2] * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          int previousCount = this.model2DSelection.length;
          this.model2DSelection = toggleSelection(this.model2DSelection, OBJ_ID);

          if (this.model2DSelection.length > previousCount) {
            // skip the same object's drawn faces
            f += allModel2Ds.num_visualFaces - (f % allModel2Ds.num_visualFaces) - 1;
          }
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {

      for (int f = 0; f < allSolids.Faces.length; f++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int OBJ_ID = f / allSolids.num_visualFaces;

        for (int j = 0; j < allSolids.Faces[f].length; j++) {

          int vNo = allSolids.Faces[f][j];

          float x = allSolids.Vertices[vNo][0] * overallScale;
          float y = allSolids.Vertices[vNo][1] * overallScale;
          float z = allSolids.Vertices[vNo][2] * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          int previousCount = this.solidSelection.length;
          this.solidSelection = toggleSelection(this.solidSelection, OBJ_ID);

          if (this.solidSelection.length > previousCount) {
            // skip the same object's drawn faces
            f += allSolids.num_visualFaces - (f % allSolids.num_visualFaces) - 1;
          }
        }
      }
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {

      for (int OBJ_ID = 0; OBJ_ID < allSections.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allSections.Faces[f].length; j++) {

          int vNo = allSections.Faces[f][j];

          float x = allSections.Vertices[vNo][0] * overallScale;
          float y = allSections.Vertices[vNo][1] * overallScale;
          float z = allSections.Vertices[vNo][2] * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.sectionSelection = toggleSelection(this.sectionSelection, OBJ_ID);
        }
      }
    }


    if (currentObjectCategory == ObjectCategory.CAMERA) {

      for (int OBJ_ID = 0; OBJ_ID < allCameras.Faces.length; OBJ_ID++) {

        int break_loops = 0;

        int include_OBJ_in_newSelection = -1;

        if (mouseButton == RIGHT) include_OBJ_in_newSelection = 0;
        if (mouseButton == LEFT) include_OBJ_in_newSelection = 1;

        int f = OBJ_ID;

        for (int j = 0; j < allCameras.Faces[f].length; j++) {

          int vNo = allCameras.Faces[f][j];

          float x = allCameras.Vertices[vNo][0] * overallScale;
          float y = allCameras.Vertices[vNo][1] * overallScale;
          float z = allCameras.Vertices[vNo][2] * overallScale;

          int decision = boxTest_vertex(x, y, z, corner1x, corner1y, corner1z, corner2x, corner2y, corner2z);
          if (decision != -1) {
            include_OBJ_in_newSelection = decision;
            break_loops = 1;
            break;
          }

          if (break_loops == 1) break;
        }

        if (include_OBJ_in_newSelection == 1) {

          this.cameraSelection = toggleSelection(this.cameraSelection, OBJ_ID);
        }
      }
    }

    selection_changed();
  }





  void deselectTerrainVertices () {
    this.terrainVertexSelection = new int [0];

    selection_changed();
  }

  void deselect_Vertices () {
    this.vertexSelection = new int [0];

    this.deselect_softSelection();

    selection_changed();
  }

  void deselect_softSelection () {
    this.softSelection = new int [0];
    this.softSelectionFalloff = new float [0];

    selection_changed();
  }

  void deselect_Faces () {
    this.faceSelection = new int [0];

    selection_changed();
  }

  void deselect_Polylines () {
    this.polylineSelection = new int [0];

    selection_changed();
  }

  void deselect_Solids () {
    this.solidSelection = new int [0];

    selection_changed();
  }

  void deselect_Cameras () {
    this.cameraSelection = new int [0];

    selection_changed();
  }

  void deselect_Sections () {
    this.sectionSelection = new int [0];

    selection_changed();
  }

  void deselect_Model1Ds () {
    this.model1DSelection = new int [0];

    selection_changed();
  }


  void deselect_Model2Ds () {
    this.model2DSelection = new int [0];

    selection_changed();
  }

  void deselect_Groups () {
    this.groupSelection = new int [0];

    selection_changed();
  }


  void deselectAll () {

    this.deselectTerrainVertices();
    this.deselect_Cameras();
    this.deselect_Sections();
    this.deselect_Solids();
    this.deselect_Model1Ds();
    this.deselect_Model2Ds();
    this.deselect_Faces();
    this.deselect_Polylines();
    this.deselect_Vertices();
    this.deselect_Groups();

    selection_changed();
  }

  void selectAll () {

    if (currentObjectCategory == ObjectCategory.TERRAIN) {
      this.terrainVertexSelection = rangeIds(Terrain.rowCount * Terrain.columnCount);
    }

    if (currentObjectCategory == ObjectCategory.MODEL1D) {
      this.model1DSelection = rangeIds(allModel1Ds.num);
    }

    if (currentObjectCategory == ObjectCategory.MODEL2D) {
      this.model2DSelection = rangeIds(allModel2Ds.num);
    }

    if (currentObjectCategory == ObjectCategory.GROUP) {
      this.groupSelection = rangeIds(allGroups.num);
    }

    if (currentObjectCategory == ObjectCategory.FACE) {
      this.faceSelection = rangeIds(allFaces.nodes.length);
    }

    if (currentObjectCategory == ObjectCategory.VERTEX) {
      this.vertexSelection = rangeIds(allPoints.getLength());
    }

    if (currentObjectCategory == ObjectCategory.POLYLINE) {
      this.polylineSelection = rangeIds(allPolylines.nodes.length);
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {
      this.solidSelection = rangeIds(allSolids.DEF.length);
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {
      this.sectionSelection = rangeIds(allSections.num);
    }

    if (currentObjectCategory == ObjectCategory.CAMERA) {
      this.cameraSelection = rangeIds(allCameras.num);
    }

    selection_changed();
  }


  void invertSelection () {

    if (currentObjectCategory == ObjectCategory.TERRAIN) {
      this.terrainVertexSelection = invertedIds(this.terrainVertexSelection, Terrain.rowCount * Terrain.columnCount);
    }

    if (currentObjectCategory == ObjectCategory.MODEL1D) {
      this.model1DSelection = invertedIds(this.model1DSelection, allModel1Ds.num);
    }

    if (currentObjectCategory == ObjectCategory.MODEL2D) {
      this.model2DSelection = invertedIds(this.model2DSelection, allModel2Ds.num);
    }

    if (currentObjectCategory == ObjectCategory.GROUP) {
      this.groupSelection = invertedIds(this.groupSelection, allGroups.num);
    }

    if (currentObjectCategory == ObjectCategory.FACE) {
      this.faceSelection = invertedIds(this.faceSelection, allFaces.nodes.length);
    }

    if (currentObjectCategory == ObjectCategory.POLYLINE) {
      this.polylineSelection = invertedIds(this.polylineSelection, allPolylines.nodes.length);
    }


    if (currentObjectCategory == ObjectCategory.VERTEX) {
      this.vertexSelection = invertedIds(this.vertexSelection, allPoints.getLength());
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {
      this.solidSelection = invertedIds(this.solidSelection, allSolids.DEF.length);
    }

    if (currentObjectCategory == ObjectCategory.SECTION) {
      this.sectionSelection = invertedIds(this.sectionSelection, allSections.num);
    }

    if (currentObjectCategory == ObjectCategory.CAMERA) {
      this.cameraSelection = invertedIds(this.cameraSelection, allCameras.num);
    }

    selection_changed();
  }









  // Kept as its own entry point (rather than inlining selectLastN(1)
  // everywhere) since it's the far more common case and every existing
  // call site (globalFunctions.pde, the "last" action word with no
  // trailing count) already reads naturally this way.
  void selectLast () {
    selectLastN(1);
  }

  // "Select the N most recently created objects of the current
  // category" - see lastNIds() above for why N is clamped rather than
  // rejected. Drives both "Select <category> last <N>" (extraCommands
  // .pde's own __SELECT__) and selectLast() (n=1) above.
  void selectLastN (int n) {

    if (currentObjectCategory == ObjectCategory.SECTION) {
      this.sectionSelection = lastNIds(allSections.num, n);
    }

    if (currentObjectCategory == ObjectCategory.CAMERA) {
      this.cameraSelection = lastNIds(allCameras.num, n);
    }

    if (currentObjectCategory == ObjectCategory.SOLID) {
      this.solidSelection = lastNIds(allSolids.DEF.length, n);
    }

    if (currentObjectCategory == ObjectCategory.MODEL1D) {
      this.model1DSelection = lastNIds(allModel1Ds.num, n);
    }

    if (currentObjectCategory == ObjectCategory.MODEL2D) {
      this.model2DSelection = lastNIds(allModel2Ds.num, n);
    }

    if (currentObjectCategory == ObjectCategory.GROUP) {
      this.groupSelection = lastNIds(allGroups.num, n);
    }

    if (currentObjectCategory == ObjectCategory.FACE) {
      this.faceSelection = lastNIds(allFaces.nodes.length, n);
    }

    if (currentObjectCategory == ObjectCategory.VERTEX) {
      this.vertexSelection = lastNIds(allPoints.getLength(), n);
    }


    if (currentObjectCategory == ObjectCategory.POLYLINE) {
      this.polylineSelection = lastNIds(allPolylines.nodes.length, n);
    }

    selection_changed();
  }



  float softSelectionFunction (float d_min) {

    float v = 0;

    if (d_min < this.softSelectionFalloffRadius) {
      v = pow(funcs.cos_ang(90 * d_min / this.softSelectionFalloffRadius), this.softSelectionFalloffPower);
    }

    return v;
  }


  void convert_Model1Ds_to_Groups () {
    this.groupSelection = groupsContaining(allGroups.Model1Ds, this.model1DSelection);
    selection_changed();
  }

  void convert_Model2Ds_to_Groups () {
    this.groupSelection = groupsContaining(allGroups.Model2Ds, this.model2DSelection);
    selection_changed();
  }


  void convert_Solids_to_Groups () {
    this.groupSelection = groupsContaining(allGroups.Solids, this.solidSelection);
    selection_changed();
  }

  void convert_Faces_to_Groups () {
    // NOTE: the original repeated this group-membership scan once per node
    // in each face; since the outcome only depends on the face index (not
    // which node triggered it) and dedup already prevents double-adding,
    // that inner loop was redundant. Removed as a behavior-preserving
    // simplification.
    this.groupSelection = groupsContaining(allGroups.Faces, this.faceSelection);
    selection_changed();
  }

  void convert_Polylines_to_Groups () {
    // See the note in convert_Faces_to_Groups() above - same simplification.
    this.groupSelection = groupsContaining(allGroups.Polylines, this.polylineSelection);
    selection_changed();
  }



  void convert_Vertices_to_Groups () {

    boolean[] Group_seen = new boolean[allGroups.num];
    IntList groupSelection_buf = new IntList();

    for (int i = 0; i < this.vertexSelection.length; i++) {
      int vNo = this.vertexSelection[i];
      appendGroupsContainingVertex(allFaces.nodes, allGroups.Faces, vNo, Group_seen, groupSelection_buf);
      appendGroupsContainingVertex(allPolylines.nodes, allGroups.Polylines, vNo, Group_seen, groupSelection_buf);
    }

    this.groupSelection = groupSelection_buf.array();

    selection_changed();
  }


  void convert_Vertices_to_Faces () {
    this.faceSelection = objectsContainingVertices(allFaces.nodes, this.vertexSelection);
    selection_changed();
  }


  void convert_Vertices_to_Polylines () {
    this.polylineSelection = objectsContainingVertices(allPolylines.nodes, this.vertexSelection);
    selection_changed();
  }

  void convert_Groups_to_Model1Ds () {
    this.model1DSelection = rangeUnion(allGroups.Model1Ds, this.groupSelection, allModel1Ds.num);
    selection_changed();
  }


  void convert_Groups_to_Model2Ds () {
    this.model2DSelection = rangeUnion(allGroups.Model2Ds, this.groupSelection, allModel2Ds.num);
    selection_changed();
  }



  void convert_Groups_to_Solids () {
    this.solidSelection = rangeUnion(allGroups.Solids, this.groupSelection, allSolids.DEF.length);
    selection_changed();
  }



  void convert_Groups_to_Faces () {
    this.faceSelection = rangeUnion(allGroups.Faces, this.groupSelection, allFaces.nodes.length);
    selection_changed();
  }


  void convert_Groups_to_Polylines () {
    this.polylineSelection = rangeUnion(allGroups.Polylines, this.groupSelection, allPolylines.nodes.length);
    selection_changed();
  }



  void convert_Groups_to_Vertices () {

    boolean[] Vertex_seen = new boolean[allPoints.getLength()];
    IntList Vertex_buf = new IntList();

    for (int i = 0; i < this.groupSelection.length; i++) {
      int OBJ_ID = this.groupSelection[i];
      appendNodesOfRange(allFaces.nodes, allGroups.getStart_Face(OBJ_ID), allGroups.getStop_Face(OBJ_ID), Vertex_seen, Vertex_buf);
      appendNodesOfRange(allPolylines.nodes, allGroups.getStart_Polyline(OBJ_ID), allGroups.getStop_Polyline(OBJ_ID), Vertex_seen, Vertex_buf);
    }

    this.vertexSelection = Vertex_buf.array();

    selection_changed();
  }


  void convert_Faces_to_Vertices () {
    this.vertexSelection = nodesOf(allFaces.nodes, this.faceSelection);
    selection_changed();
  }


  void convert_Polylines_to_Vertices () {
    this.vertexSelection = nodesOf(allPolylines.nodes, this.polylineSelection);
    selection_changed();
  }




  void convert_Vertex_to_softSelection () {

    int[] keep_selection_vertexSelection = this.vertexSelection;

    this.convert_Vertices_to_Groups();

    this.convert_Groups_to_Vertices();

    this.softSelection = new int[this.vertexSelection.length];
    this.softSelectionFalloff = new float[this.vertexSelection.length];

    for (int q = 0; q < this.vertexSelection.length; q++) {

      int n = this.vertexSelection[q];

      float d_min = FLOAT_undefined;

      for (int p = 0; p < keep_selection_vertexSelection.length; p++) {

        int m = keep_selection_vertexSelection[p];

        float d = dist(allPoints.getX(m), allPoints.getY(m), allPoints.getZ(m), allPoints.getX(n), allPoints.getY(n), allPoints.getZ(n));

        if (d_min > d) {
          d_min = d;
        }
      }

      this.softSelectionFalloff[q] = this.softSelectionFunction(d_min);
    }

    this.softSelection = this.vertexSelection;

    this.vertexSelection = keep_selection_vertexSelection;

    selection_changed();
  }



  void selectNearVertices () {

    if ((currentObjectCategory == ObjectCategory.GROUP) ||
        (currentObjectCategory == ObjectCategory.FACE) ||
        (currentObjectCategory == ObjectCategory.VERTEX)) {

      if (currentObjectCategory == ObjectCategory.GROUP) {

        this.convert_Groups_to_Vertices();
      }

      if (currentObjectCategory == ObjectCategory.FACE) {

        this.convert_Faces_to_Vertices();
      }

      if (currentObjectCategory == ObjectCategory.POLYLINE) {

        this.convert_Polylines_to_Vertices();
      }

      this.vertexSelection = sort(this.vertexSelection);

      int[] pre_Selection_vertexSelection = this.vertexSelection;

      boolean[] Vertex_seen = new boolean[allPoints.getLength()];
      for (int i = 0; i < this.vertexSelection.length; i++) {
        Vertex_seen[this.vertexSelection[i]] = true;
      }
      IntList Vertex_buf = new IntList();
      for (int i = 0; i < this.vertexSelection.length; i++) {
        Vertex_buf.append(this.vertexSelection[i]);
      }

      for (int vNo = allPoints.getLength() - 1; vNo >= 0; vNo--) {

        int isNearEnough = -1;

        for (int i = 0; i < pre_Selection_vertexSelection.length; i++) {

          int q = pre_Selection_vertexSelection[i];

          if (!Vertex_seen[vNo]) {

            float d = dist(allPoints.getX(q), allPoints.getY(q), allPoints.getZ(q), allPoints.getX(vNo), allPoints.getY(vNo), allPoints.getZ(vNo));

            if (d <= User3D.modifierWeldThreshold) {

              isNearEnough = 1;

              break;
            }
          }
        }


        if (isNearEnough == 1) {
          Vertex_seen[vNo] = true;
          Vertex_buf.append(vNo);
        }
      }

      this.vertexSelection = Vertex_buf.array();

      selection_changed();
    }
  }


  void isolatedVertices_Scene () {

    IntList Vertex_buf = new IntList();

    for (int vNo = allPoints.getLength() - 1; vNo >= 0; vNo--) {

      int found = -1;

      if (found == -1) {
        for (int i = 0; i < allFaces.nodes.length; i++) {
          for (int j = 0; j < allFaces.nodes[i].length; j++) {
            if (allFaces.nodes[i][j] == vNo) {
              found = 1;
            }
          }
        }
      }

      if (found == -1) {
        for (int i = 0; i < allPolylines.nodes.length; i++) {
          for (int j = 0; j < allPolylines.nodes[i].length; j++) {
            if (allPolylines.nodes[i][j] == vNo) {
              found = 1;
            }
          }
        }
      }

      if (found == -1) {
        Vertex_buf.append(vNo);
      }
    }

    this.vertexSelection = Vertex_buf.array();

    switch_category(ObjectCategory.VERTEX);
  }









  int[] get_Face_Vertices () {

    IntList FaceVertices = new IntList();
    boolean[] seen = new boolean[allPoints.getLength()];

    // Bounds-checked both ways now - f against allFaces.nodes.length
    // (a selection can go stale relative to live data, same reasoning
    // as calculate_BoundingBox()'s own GROUP branch) and vNo against
    // seen.length (allPoints.getLength()): a face's own stored vertex
    // index exceeding the current point pool's length is the one this
    // function (and its two siblings below) never actually guarded
    // against - get_Group_Vertices() already bounds-checked f for
    // exactly the first reason, but still indexed seen[vNo] unguarded.
    for (int o = this.faceSelection.length - 1; o >= 0; o--) {

      int OBJ_ID = this.faceSelection[o];

      int f = OBJ_ID;

      if (f < allFaces.nodes.length) {
        for (int j = 0; j < allFaces.nodes[f].length; j++) {
          int vNo = allFaces.nodes[f][j];

          if ((vNo < seen.length) && !seen[vNo]) {
            seen[vNo] = true;
            FaceVertices.append(vNo);
          }
        }
      }
    }

    return FaceVertices.array();
  }


  int[] get_Polyline_Vertices () {

    IntList PolylineVertices = new IntList();
    boolean[] seen = new boolean[allPoints.getLength()];

    // See get_Face_Vertices()'s own comment just above - same fix, same
    // reasoning, mirrored here for allPolylines.
    for (int o = this.polylineSelection.length - 1; o >= 0; o--) {

      int OBJ_ID = this.polylineSelection[o];

      int f = OBJ_ID;

      if (f < allPolylines.nodes.length) {
        for (int j = 0; j < allPolylines.nodes[f].length; j++) {
          int vNo = allPolylines.nodes[f][j];

          if ((vNo < seen.length) && !seen[vNo]) {
            seen[vNo] = true;
            PolylineVertices.append(vNo);
          }
        }
      }
    }

    return PolylineVertices.array();
  }



  int[] get_Group_Vertices () {

    IntList PolymeshVertices = new IntList();
    boolean[] seen = new boolean[allPoints.getLength()];

    for (int o = this.groupSelection.length - 1; o >= 0; o--) {

      int OBJ_ID = this.groupSelection[o];

      for (int f = allGroups.getStart_Face(OBJ_ID); f <= allGroups.getStop_Face(OBJ_ID); f++) {

        if ((0 <= f) && (f < allFaces.nodes.length)) {
          for (int j = 0; j < allFaces.nodes[f].length; j++) {

            int vNo = allFaces.nodes[f][j];

            // f was already guarded above; vNo (the face's own stored
            // vertex index) wasn't - see get_Face_Vertices()'s own
            // comment on why that's the actual gap.
            if ((vNo < seen.length) && !seen[vNo]) {
              seen[vNo] = true;
              PolymeshVertices.append(vNo);
            }
          }
        }
      }



      for (int f = allGroups.getStart_Polyline(OBJ_ID); f <= allGroups.getStop_Polyline(OBJ_ID); f++) {

        if ((0 <= f) && (f < allPolylines.nodes.length)) {
          for (int j = 0; j < allPolylines.nodes[f].length; j++) {

            int vNo = allPolylines.nodes[f][j];

            if ((vNo < seen.length) && !seen[vNo]) {
              seen[vNo] = true;
              PolymeshVertices.append(vNo);
            }
          }
        }
      }
    }

    return PolymeshVertices.array();
  }



  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);

    XML_setInt(parent, "positionVectorIndex", this.positionVectorIndex);
    XML_setInt(parent, "rotationVectorIndex", this.rotationVectorIndex);
    XML_setInt(parent, "scaleVectorIndex", this.scaleVectorIndex);
    XML_setFloat(parent, "position", this.position);
    XML_setFloat(parent, "rotation", this.rotation);
    XML_setFloat(parent, "scale", this.scale);
    XML_setInt(parent, "pivotAlignmentX", this.pivotAlignmentX);
    XML_setInt(parent, "pivotAlignmentY", this.pivotAlignmentY);
    XML_setInt(parent, "pivotAlignmentZ", this.pivotAlignmentZ);

    XML_setBoolean(parent, "faceDisplayEdges", this.faceDisplayEdges);
    XML_setBoolean(parent, "faceDisplayVertexSelection", this.faceDisplayVertexSelection);
    XML_setBoolean(parent, "polylineDisplayVertexSelection", this.polylineDisplayVertexSelection);
    XML_setBoolean(parent, "vertexDisplayMarkers", this.vertexDisplayMarkers);
    XML_setBoolean(parent, "polylineDisplayVertices", this.polylineDisplayVertices);
    XML_setBoolean(parent, "groupDisplayPivot", this.groupDisplayPivot);
    XML_setBoolean(parent, "pivotDisplayReference", this.pivotDisplayReference);
    XML_setBoolean(parent, "groupDisplayEdges", this.groupDisplayEdges);
    XML_setBoolean(parent, "groupDisplayBox", this.groupDisplayBox);
    XML_setBoolean(parent, "model2DDisplayBounds", this.model2DDisplayBounds);
    XML_setBoolean(parent, "model1DDisplayBounds", this.model1DDisplayBounds);
    XML_setBoolean(parent, "solidDisplayEdges", this.solidDisplayEdges);
    XML_setBoolean(parent, "sectionDisplayEdges", this.sectionDisplayEdges);
    XML_setBoolean(parent, "cameraDisplayFrustum", this.cameraDisplayFrustum);
    XML_setBoolean(parent, "terrainDisplayVertices", this.terrainDisplayVertices);

    XML_setString(parent, "terrainVertexSelection", idsToXML(this.terrainVertexSelection));
    XML_setString(parent, "model1DSelection", idsToXML(this.model1DSelection));
    XML_setString(parent, "model2DSelection", idsToXML(this.model2DSelection));
    XML_setString(parent, "groupSelection", idsToXML(this.groupSelection));
    XML_setString(parent, "faceSelection", idsToXML(this.faceSelection));
    XML_setString(parent, "polylineSelection", idsToXML(this.polylineSelection));
    XML_setString(parent, "solidSelection", idsToXML(this.solidSelection));
    XML_setString(parent, "sectionSelection", idsToXML(this.sectionSelection));
    XML_setString(parent, "cameraSelection", idsToXML(this.cameraSelection));
    XML_setString(parent, "vertexSelection", idsToXML(this.vertexSelection));

    XML_setString(parent, "softSelection", idsToXML(this.softSelection));
    XML_setString(parent, "softSelectionFalloff", floatsToXML(this.softSelectionFalloff));
    XML_setFloat(parent, "softSelectionFalloffPower", this.softSelectionFalloffPower);
    XML_setFloat(parent, "softSelectionFalloffRadius", this.softSelectionFalloffRadius);
  }




  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    this.positionVectorIndex = XML_getInt(parent, "positionVectorIndex");
    this.rotationVectorIndex = XML_getInt(parent, "rotationVectorIndex");
    this.scaleVectorIndex = XML_getInt(parent, "scaleVectorIndex");
    this.position = XML_getFloat(parent, "position");
    this.rotation = XML_getFloat(parent, "rotation");
    this.scale = XML_getFloat(parent, "scale");
    this.pivotAlignmentX = XML_getInt(parent, "pivotAlignmentX");
    this.pivotAlignmentY = XML_getInt(parent, "pivotAlignmentY");
    this.pivotAlignmentZ = XML_getInt(parent, "pivotAlignmentZ");

    this.pivotDisplayReference = XML_getBoolean(parent, "pivotDisplayReference");
    this.groupDisplayPivot = XML_getBoolean(parent, "groupDisplayPivot");
    this.groupDisplayEdges = XML_getBoolean(parent, "groupDisplayEdges");
    this.groupDisplayBox = XML_getBoolean(parent, "groupDisplayBox");
    this.faceDisplayEdges = XML_getBoolean(parent, "faceDisplayEdges");
    this.faceDisplayVertexSelection = XML_getBoolean(parent, "faceDisplayVertexSelection");
    this.polylineDisplayVertexSelection = XML_getBoolean(parent, "polylineDisplayVertexSelection");
    this.vertexDisplayMarkers = XML_getBoolean(parent, "vertexDisplayMarkers");
    this.polylineDisplayVertices = XML_getBoolean(parent, "polylineDisplayVertices");
    this.model2DDisplayBounds = XML_getBoolean(parent, "model2DDisplayBounds");
    this.model1DDisplayBounds = XML_getBoolean(parent, "model1DDisplayBounds");
    this.solidDisplayEdges = XML_getBoolean(parent, "solidDisplayEdges");
    this.sectionDisplayEdges = XML_getBoolean(parent, "sectionDisplayEdges");
    this.cameraDisplayFrustum = XML_getBoolean(parent, "cameraDisplayFrustum");
    this.terrainDisplayVertices = XML_getBoolean(parent, "terrainDisplayVertices");

    this.terrainVertexSelection = idsFromXML(XML_getString(parent, "terrainVertexSelection"));
    this.model1DSelection = idsFromXML(XML_getString(parent, "model1DSelection"));
    this.model2DSelection = idsFromXML(XML_getString(parent, "model2DSelection"));
    this.groupSelection = idsFromXML(XML_getString(parent, "groupSelection"));
    this.faceSelection = idsFromXML(XML_getString(parent, "faceSelection"));
    this.polylineSelection = idsFromXML(XML_getString(parent, "polylineSelection"));
    this.solidSelection = idsFromXML(XML_getString(parent, "solidSelection"));
    this.sectionSelection = idsFromXML(XML_getString(parent, "sectionSelection"));
    this.cameraSelection = idsFromXML(XML_getString(parent, "cameraSelection"));
    this.vertexSelection = idsFromXML(XML_getString(parent, "vertexSelection"));

    this.softSelection = idsFromXML(XML_getString(parent, "softSelection"));
    this.softSelectionFalloff = floatsFromXML(XML_getString(parent, "softSelectionFalloff"));
    this.softSelectionFalloffPower = XML_getFloat(parent, "softSelectionFalloffPower");
    this.softSelectionFalloffRadius = XML_getFloat(parent, "softSelectionFalloffRadius");
  }

}

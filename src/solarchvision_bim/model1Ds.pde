class Model1Ds {

  final static String CLASS_STAMP = "model1D";

  Model1Ds () { // constructor
    makeEmpty(0);
  }

  int elementSegments = 5; // number of polygons to create each cone

  boolean displayAll = true;
  boolean displayLeaves = true;

  int num;
  float[][] f_data;
  int[][]   i_data;

  // Opaque, caller-defined JSON metadata, one entry per tree - "" is the
  // canonical "nothing here" value (see extraParamsHelpers.pde's own
  // comment, shared with faces.pde/polylines.pde/groups.pde). Parsed
  // lazily, only via getExtraParamsObject()/setExtraParamsObject() below,
  // never during to_XML/from_XML or any structural resize.
  String[] extraParams;

  // Whether each tree is drawn/exported at all - 1 (the default, see
  // ensureVisibilityLength() below) is visible, 0 is hidden - same
  // signed-int convention as Faces'/Polylines' own getVisibility()/
  // setVisibility() (faces.pde).
  int[] visibility;

  // A per-tree construction-schedule completion fraction, 0..1 - 1 (the
  // default, see ensurePhaseRatioLength() below) is "already built",
  // same convention and same self-healing shape as visibility just
  // above, mirroring Faces'/Polylines' own getPhaseRatio()/setPhaseRatio()
  // (faces.pde). Set by hand (Properties panel/Reassign) or import only -
  // no auto-ranking modifier for trees, unlike Faces' own
  // autoPhaseRatioFaces_Selection().
  float[] phaseRatio;

  void makeEmpty (int n) {
    beginScene3DChange();

    this.num = n;
    this.f_data = new float [n][11];
    this.i_data = new int   [n][3];
    this.extraParams = new String [n];
    java.util.Arrays.fill(this.extraParams, "");
    this.visibility = new int [n];
    java.util.Arrays.fill(this.visibility, 1);
    this.phaseRatio = new float [n];
    java.util.Arrays.fill(this.phaseRatio, 1);

    if (allGroups != null) {
      for (int q = 0; q < allGroups.num; q++) {
        allGroups.Model1Ds[q][0] = 0;
        allGroups.Model1Ds[q][1] = -1;
      }
    }

    if (Select3D != null) {
      Select3D.deselect_Groups();
      Select3D.deselect_Model1Ds();
    }

    endScene3DChange();
  }


  // New-from-scratch tree - no source to inherit extraParams from, so it
  // gets this field's own "nothing here" default (""), same as faces
  // .pde's/polylines.pde's own create(). Delegates to the explicit-
  // extraParams overload below.
  void create (int type, int seed, int degreeMax, float x, float y, float z, float s, float rot, float tilt, float twist, float ratio, float base, float trunkSize, float leafSize) {
    this.create(type, seed, degreeMax, x, y, z, s, rot, tilt, twist, ratio, base, trunkSize, leafSize, "");
  }

  // Same as the no-extraParams overload above, but lets the caller supply
  // the new tree's extraParams directly - e.g. clone3D.pde's
  // cloneModel1D() passes its source tree's own extraParams straight
  // through here, instead of this blind-append default plus a later
  // setExtraParams() fixup. Note this is still a blind append - it does
  // NOT self-heal extraParams against f_data/i_data here (see
  // ensureExtraParamsLength()'s own comment); a caller about to index
  // extraParams at this.f_data.length - 1 right after create() calls
  // ensureExtraParamsLength() itself first, same as cloneFace()/
  // clonePolyline() do.
  void create (int type, int seed, int degreeMax, float x, float y, float z, float s, float rot, float tilt, float twist, float ratio, float base, float trunkSize, float leafSize, String extraParams) {

    int[][] new_i_data = {
      {
        type, seed, degreeMax
      }
    };
    this.i_data = (int[][]) concat(this.i_data, new_i_data);

    float[][] new_f_data = {
      {
        x, y, z, s, rot, tilt, twist, ratio, base, trunkSize, leafSize
      }
    };
    this.f_data = (float[][]) concat(this.f_data, new_f_data);

    this.extraParams = (String[]) concat(this.extraParams, new String[]{ extraParams });

    // Same reasoning as solids.pde's own create() - keeps visibility
    // eagerly grown alongside extraParams/f_data/i_data here, rather
    // than relying solely on getVisibility()'s own lazy padding.
    this.visibility = concat(this.visibility, new int[]{ 1 });

    // A brand-new tree always starts at phaseRatio 1 (complete), same
    // reasoning/default as Faces'/Polylines' own create() - kept in the
    // same eager lockstep as visibility just above.
    this.phaseRatio = concat(this.phaseRatio, new float[]{ 1 });

    this.num += 1;

    if (User3D.creatorMeshOrSolidMode != 0) {

      randomSeed(seed); // ??

//this.branch_add_allSolids();
    }


    if (allGroups.num > 0) allGroups.Model1Ds[allGroups.num - 1][1] = this.num - 1;

  }


  float getX (int n) {
    return this.f_data[n][0];
  }

  float getY (int n) {
    return this.f_data[n][1];
  }

  float getZ (int n) {
    return this.f_data[n][2];
  }

  float getScale (int n) {
    return this.f_data[n][3];
  }

  float getRotation (int n) {
    return this.f_data[n][4];
  }

  float getBranchTilt (int n) {
    return this.f_data[n][5];
  }

  float getBranchTwist (int n) {
    return this.f_data[n][6];
  }

  float getBranchRatio (int n) {
    return this.f_data[n][7];
  }

  float getTreeBase (int n) {
    return this.f_data[n][8];
  }

  float getTrunkSize (int n) {
    return this.f_data[n][9];
  }

  float getLeafSize (int n) {
    return this.f_data[n][10];
  }

  void setX (int n, float f) {
    this.f_data[n][0] = f;
  }

  void setY (int n, float f) {
    this.f_data[n][1] = f;
  }

  void setZ (int n, float f) {
    this.f_data[n][2] = f;
  }

  void setScale (int n, float f) {
    this.f_data[n][3] = f;
  }

  void setRotation (int n, float f) {
    this.f_data[n][4] = f;
  }

  void setBranchTilt (int n, float f) {
    this.f_data[n][5] = f;
  }

  void setBranchTwist (int n, float f) {
    this.f_data[n][6] = f;
  }

  void setBranchRatio (int n, float f) {
    this.f_data[n][7] = f;
  }

  void setTreeBase (int n, float f) {
    this.f_data[n][8] = f;
  }

  void setTrunkSize (int n, float f) {
    this.f_data[n][9] = f;
  }

  void setLeafSize (int n, float f) {
    this.f_data[n][10] = f;
  }


  void move (int n, float dx, float dy, float dz) {
    this.f_data[n][0] += dx;
    this.f_data[n][1] += dy;
    this.f_data[n][2] += dz;
  }

  void magS (int n, float f) {
    this.f_data[n][3] *= f;
  }


  int getType (int n) {
    return this.i_data[n][0];
  }

  int getSeed (int n) {
    return this.i_data[n][1];
  }

  int getDegreeMax (int n) {
    return this.i_data[n][2];
  }



  void setType (int n, int t) {
    this.i_data[n][0] = t;
  }

  void setSeed (int n, int t) {
    this.i_data[n][1] = t;
  }

  void setDegreeMax (int n, int t) {
    this.i_data[n][2] = t;
  }

  // Defensive against extraParams being shorter than f_data/i_data (or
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

  // Pads (or, in principle, trims) extraParams to exactly this.f_data's
  // own current length, filling any new/missing entries with "" - same
  // self-healing purpose as faces.pde's own ensureExtraParamsLength().
  void ensureExtraParamsLength () {
    if (this.extraParams != null && this.extraParams.length == this.f_data.length) return;
    String[] resized = new String[this.f_data.length];
    int copyLen = (this.extraParams == null) ? 0 : min(this.extraParams.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.extraParams[i];
    for (int i = copyLen; i < resized.length; i++) resized[i] = "";
    this.extraParams = resized;
  }

  // Defensive against visibility being shorter than f_data (or null) at
  // the time of the call - self-heals via ensureVisibilityLength()
  // below, then reads as visible (1) past the end rather than throwing.
  int getVisibility (int n) {
    this.ensureVisibilityLength();
    if (n < 0 || n >= this.visibility.length) return 1;
    return this.visibility[n];
  }

  void setVisibility (int n, int visibility) {
    this.ensureVisibilityLength();
    this.visibility[n] = visibility;
  }

  // Pads (or, in principle, trims) visibility to exactly this.f_data's
  // own current length, filling any new/missing entries with 1
  // (visible) - same self-healing purpose/shape as
  // ensureExtraParamsLength() just above.
  void ensureVisibilityLength () {
    if (this.visibility != null && this.visibility.length == this.f_data.length) return;
    int[] resized = new int[this.f_data.length];
    int copyLen = (this.visibility == null) ? 0 : min(this.visibility.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.visibility[i];
    for (int i = copyLen; i < resized.length; i++) resized[i] = 1;
    this.visibility = resized;
  }

  // Defensive against phaseRatio being shorter than f_data (or null) at
  // the time of the call - self-heals via ensurePhaseRatioLength()
  // below, then reads as complete (1) past the end rather than throwing,
  // same shape as getVisibility() just above.
  float getPhaseRatio (int n) {
    this.ensurePhaseRatioLength();
    if (n < 0 || n >= this.phaseRatio.length) return 1;
    return this.phaseRatio[n];
  }

  void setPhaseRatio (int n, float p) {
    this.ensurePhaseRatioLength();
    this.phaseRatio[n] = constrain(p, 0, 1);
  }

  // Pads (or, in principle, trims) phaseRatio to exactly this.f_data's
  // own current length, filling any new/missing entries with 1
  // (complete) - same self-healing purpose/shape as
  // ensureVisibilityLength() just above.
  void ensurePhaseRatioLength () {
    if (this.phaseRatio != null && this.phaseRatio.length == this.f_data.length) return;
    float[] resized = new float[this.f_data.length];
    int copyLen = (this.phaseRatio == null) ? 0 : min(this.phaseRatio.length, resized.length);
    for (int i = 0; i < copyLen; i++) resized[i] = this.phaseRatio[i];
    for (int i = copyLen; i < resized.length; i++) resized[i] = 1;
    this.phaseRatio = resized;
  }

  // The tree's own effective radius after phaseRatio scaling - draw()'s
  // and build_win3DCache()'s own "rad" is this, in raw/unscaled units
  // (matching getScale()'s own units; overallScale/WIN3D.scale are
  // applied by each caller separately, same convention as getX/Y/Z).
  // Pulled out into its own small, pure method specifically so it's
  // unit-testable without a real WIN3D.graphics context - see
  // test/README.md's "Extending this" section. At phaseRatio 0 this is
  // 0, which makeBranch()/drawElement() turn into zero-size geometry
  // (no division anywhere in that recursion), so the tree disappears
  // rather than throwing or producing NaNs.
  float phaseRatioScaledRadius (int n) {
    return this.getScale(n) * this.getPhaseRatio(n) * 0.25;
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

  // Resets every model1d's own extraParams back to "" (its documented
  // default, above) regardless of selection - see faces.pde's own
  // identical method for the full reasoning.
  void stripAllExtraParams () {
    this.ensureExtraParamsLength();
    for (int n = 0; n < this.extraParams.length; n++) this.extraParams[n] = "";
  }












  int nStart;
  float branchTilt;
  float branchTwist;
  float branchRatio;
  float treeBase;
  float leafSize;

  // Seed's own "whole-tree variant pick" - getSeed()/setSeed()'s own
  // Modify Selected spinner (uiRollout.pde, -1..32767) and the Creator
  // Model1D Seed spinner (valueModifier.pde, same range, "-1:random,
  // 0-99 choice" per user3D.pde's own comment on creatorModel1DSeed)
  // both write a plain int, but until now nothing downstream ever read
  // it for anything but randomSeed(seed) immediately followed by a
  // fully deterministic branch walk (makeBranch()/cacheBranch() - no
  // random() call anywhere in either) - so every tree with the same
  // explicit fields (Degree Max, Branch Tilt/Twist/Ratio, Tree Base)
  // came out as an exact clone regardless of Seed, which is this
  // method's own reason for existing. Called once per tree, right
  // after this.branchTilt/branchTwist/branchRatio are set from that
  // tree's own getters and right before makeBranch()/cacheBranch()
  // walks them (draw()'s own immediate-render branch and
  // build_win3DCache(), the only two places that do either) - a single
  // roll per tree, not re-rolled per branch/recursion level, so one
  // tree's own shape stays internally consistent rather than noisy,
  // while two trees sharing every explicit field but a different Seed
  // come out as recognizable variants of each other instead of clones.
  // randomSeed(seed) first makes the roll reproducible frame to frame
  // for the same seed (same reason every other per-tree field here is
  // re-read fresh each pass rather than cached) - this replaces the
  // two previous bare randomSeed(seed) calls at this method's own call
  // sites, which is why removing this method's own effect would make
  // Seed inert again, exactly the bug this fixes. Deltas are kept small
  // relative to each field's own Modify Selected range (uiRollout.pde's
  // own bounds: Branch Tilt/Twist 0-360, Branch Ratio 0.05-1) so Seed
  // nudges the shape without overriding what the user actually set -
  // branchRatio is reclamped to its own valid range afterward since a
  // delta could otherwise push it to 0 or negative, which makeBranch()'s
  // own recursive w*branchRatio/h*branchRatio scaling has no defense
  // against.
  void applySeedVariant (int seed) {
    randomSeed(seed);
    this.branchTilt  += random(-8, 8);
    this.branchTwist += random(-8, 8);
    this.branchRatio = constrain(this.branchRatio + random(-0.05, 0.05), 0.05, 1);
  }

  // --- WIN3D retained-mode cache -------------------------------------------
  // Same idea as faces.pde's cache: orbiting/panning/zooming WIN3D's camera
  // doesn't change any tree's shape or position, only the view matrix, so
  // there's no need to re-walk the recursive branch generator every such
  // frame. Unlike Faces, colors here are fixed constants (trunk/leaf), so
  // the only thing that invalidates this cache is the tree data itself
  // changing - which already goes through the same pervasive endScene3DChange()
  // hook used for every create/edit/move/delete of a Model1D (confirmed by
  // checking move3D.pde/rotate3D.pde/scale3D.pde/drop3D.pde/edit3D.pde's
  // call sites), so a single generation counter bumped there is enough -
  // no scalar-state comparison needed like Faces' shading knobs required.
  int winCacheGeneration = 0;
  PShape win3DCache = null;
  int win3DCache_builtGeneration = -1;

  // Flat, UNSCALED (raw model-space, matching allPoints.getX/Y/Z()'s own
  // convention - see faces.pde's own TypeWindow.RENDER branch, which
  // populates entirePointsX/Y/Z the same unscaled way) point/face lists,
  // built in the exact same pass as win3DCache above (cacheLocalFace()
  // appends to both). These use tree-local indices, not the spatial
  // grid's global ones - addToFaceGrid() below offsets them when copying
  // this cache into the global entirePointsX/Y/Z/entireFaces (see
  // isIntersectedFaces.pde), since those lists are rebuilt fresh every
  // call to buildFaceGrid(). Kept in sync with win3DCache's own validity,
  // not tracked separately.
  ArrayList<Float> win3DCache_modelPointsX = new ArrayList<Float>();
  ArrayList<Float> win3DCache_modelPointsY = new ArrayList<Float>();
  ArrayList<Float> win3DCache_modelPointsZ = new ArrayList<Float>();
  ArrayList<int[]> win3DCache_modelFaces = new ArrayList<int[]>();

  float[][] Vertices;
  int[][] Faces;

  int tree_id = -1; // internal
  int _turn = -1; // internal
  int target_window; // internal

  void draw (int tar_win) {

    target_window = tar_win;

    this.Faces = new int [this.num][4];
    this.Vertices = new float [4 * this.num][3];

    boolean proceed = true;

    if (this.displayAll == false) {
      proceed = false;
    }

    if ((target_window == TypeWindow.STUDY) ||
        (target_window == TypeWindow.WORLD)) {

      proceed = false;
    }


    if (proceed) {

      if (target_window == TypeWindow.OBJ3D) {
        if (User3D.exporterMaterialLibrary) {

          if (this.num != 0) {

            mtlOutput.println("newmtl " + "Tree3D_Trunk");
            mtlOutput.println("\tilum 2"); // 0:Color on and Ambient off, 1:Color on and Ambient on, 2:Highlight on, etc.
            mtlOutput.println("\tKa 1.000 0.750 0.500"); // ambient
            mtlOutput.println("\tKd 1.000 0.750 0.500"); // diffuse
            mtlOutput.println("\tKs 0.000 0.000 0.000"); // specular
            mtlOutput.println("\tNs 10.00"); // 0-1000 specular exponent
            mtlOutput.println("\tNi 1.500"); // 0.001-10 (glass:1.5) optical_density (index of refraction)

            mtlOutput.println("\td 1.000"); //  0-1 transparency  d = Tr, or maybe d = 1 - Tr
            mtlOutput.println("\tTr 1.000"); //  0-1 transparency
            mtlOutput.println("\tTf 1.000 1.000 1.000"); //  transmission filter


            mtlOutput.println("newmtl " + "Tee3D_Leaf");
            mtlOutput.println("\tilum 2"); // 0:Color on and Ambient off, 1:Color on and Ambient on, 2:Highlight on, etc.
            mtlOutput.println("\tKa 0.500 0.750 0.250"); // ambient
            mtlOutput.println("\tKd 0.500 0.750 0.250"); // diffuse
            mtlOutput.println("\tKs 0.000 0.000 0.000"); // specular
            mtlOutput.println("\tNs 10.00"); // 0-1000 specular exponent
            mtlOutput.println("\tNi 1.500"); // 0.001-10 (glass:1.5) optical_density (index of refraction)

            mtlOutput.println("\td 1.000"); //  0-1 transparency  d = Tr, or maybe d = 1 - Tr
            mtlOutput.println("\tTr 1.000"); //  0-1 transparency
            mtlOutput.println("\tTf 1.000 1.000 1.000"); //  transmission filter
          }
        }
      }



      for (int f = 0; f < this.num; f++) {

        tree_id = f;

        float x = this.getX(f);
        float y = this.getY(f);
        float z = this.getZ(f);

        // phaseRatioScaledRadius() scales the whole tree uniformly (width
        // and height together, since both derive from rad below),
        // anchored at its base (x, y, z) - the tree is translated to its
        // base before makeBranch() ever uses rad, so shrinking rad
        // shrinks the tree toward that planted point rather than its own
        // centroid. At phaseRatio 0 the tree is zero-size (effectively
        // invisible); see phaseRatioScaledRadius()'s own comment.
        float rad = this.phaseRatioScaledRadius(f);
        float rot = this.getRotation(f);

        int n = this.getType(f);

        int seed = this.getSeed(f);

        float trunkSize = this.getTrunkSize(f);

        leafSize = this.getLeafSize(f);

        branchTilt = this.getBranchTilt(f);
        branchTwist = this.getBranchTwist(f);
        branchRatio = this.getBranchRatio(f);
        treeBase = this.getTreeBase(f);

        nStart = this.getDegreeMax(f);


        if (n == 0) {

          if (target_window == TypeWindow.OBJ3D) {

            num_vertices_added = 0;

            if (User3D.exporterMaintainPolygons == 1) {
              obj_lastGroupNumber += 1;
              objOutput.println("g Model1Ds_" + nf(f, 0));
            }
          }


          int end_turn = 1;
          if (target_window == TypeWindow.OBJ3D) end_turn = 3;

          for (_turn = 1; _turn <= end_turn; _turn++) {

            // Camera-only WIN3D frames (orbit/pan/zoom/roll) with a valid
            // cache skip the recursive branch walk entirely here - the
            // whole forest is drawn once, after the loop, via the cached
            // PShape (see win3DCache_isValid() below). Any other
            // target_window (SHADOW/OBJ3D) always takes this branch
            // unchanged, same as before this cache existed.
            boolean skipImmediateTreeRender = (target_window == TypeWindow.WIN3D) && this.win3DCache_isValid();

            float treeHeight0 = rad;
            float treeWidth0 = rad * trunkSize * 0.15;

            if (!skipImmediateTreeRender) {

              WIN3D.graphics.pushMatrix();

              WIN3D.graphics.scale(overallScale * WIN3D.scale);
              WIN3D.graphics.translate(x, -y, z);
              WIN3D.graphics.rotateZ(rot);

              this.applySeedVariant(seed);

              // Call to draw the tree
              this.makeBranch(treeWidth0, treeHeight0, nStart);

              WIN3D.graphics.popMatrix();
            }





            // ----------------
            x *= overallScale;
            y *= overallScale;
            z *= overallScale;
            rad *= overallScale;
            // ----------------

            float t = PI + WIN3D.rotationZ * PI / 180.0;
            if (WIN3D.projectionTypeIndex == 1) t = atan2(y - WIN3D.cameraY, x - WIN3D.cameraX) + 0.5 * PI;


            this.Vertices[f * 4 + 0][0] = (x - rad * cos(t)) / overallScale;
            this.Vertices[f * 4 + 0][1] = (y - rad * sin(t)) / overallScale;
            this.Vertices[f * 4 + 0][2] = (z) / overallScale;

            this.Vertices[f * 4 + 1][0] = (x + rad * cos(t)) / overallScale;
            this.Vertices[f * 4 + 1][1] = (y + rad * sin(t)) / overallScale;
            this.Vertices[f * 4 + 1][2] = (z) / overallScale;

            this.Vertices[f * 4 + 2][0] = (x + rad * cos(t)) / overallScale;
            this.Vertices[f * 4 + 2][1] = (y + rad * sin(t)) / overallScale;
            this.Vertices[f * 4 + 2][2] = (z + 2 * rad) / overallScale;

            this.Vertices[f * 4 + 3][0] = (x - rad * cos(t)) / overallScale;
            this.Vertices[f * 4 + 3][1] = (y - rad * sin(t)) / overallScale;
            this.Vertices[f * 4 + 3][2] = (z + 2 * rad) / overallScale;

            this.Faces[f][0] = f * 4 + 0;
            this.Faces[f][1] = f * 4 + 1;
            this.Faces[f][2] = f * 4 + 2;
            this.Faces[f][3] = f * 4 + 3;

          }


          if (target_window == TypeWindow.OBJ3D) {
            obj_lastVertexNumber += num_vertices_added;
            obj_lastVtextureNumber += num_vertices_added;
          }


        }
      }

      if (target_window == TypeWindow.WIN3D) {
        if (this.win3DCache_isValid()) {
          // Every instance above skipped its immediate-mode render (cache
          // was valid going in) - draw the whole cached forest in one call.
          WIN3D.graphics.shape(this.win3DCache);
        } else {
          // Every instance above just rendered itself immediately as
          // before, so this frame's on-screen output is already correct.
          // Rebuild the cache now so the next camera-only frame can take
          // the fast path above instead.
          this.win3DCache = this.build_win3DCache();
          this.win3DCache_recordState();
        }
      }
    }
  }


  // --- WIN3D retained-mode cache (see field block above) -------------------

  boolean win3DCache_isValid () {
    return this.win3DCache != null && this.win3DCache_builtGeneration == this.winCacheGeneration;
  }

  void win3DCache_recordState () {
    this.win3DCache_builtGeneration = this.winCacheGeneration;
  }

  // Rebuilds the cached PShape for every tree. This is a parallel port of
  // makeBranch()/drawElement()/drawTrunk()/drawLeaf()/drawLocalFace()'s
  // WIN3D-only behavior - same recursion, same per-instance parameters,
  // same geometry math - except it tracks its own PMatrix3D instead of
  // calling WIN3D.graphics.pushMatrix()/translate()/rotateZ()/rotateY(),
  // and bakes the resulting absolute (camera-independent) coordinates into
  // plain PShape children instead of issuing them straight to
  // WIN3D.graphics. PMatrix3D's translate/rotateZ/rotateY/scale are the
  // same matrix-stack math PGraphics uses internally, so composing them by
  // hand here mirrors pushMatrix()/popMatrix() exactly. The original
  // draw()/makeBranch()/etc. are untouched and still used as-is for
  // SHADOW/OBJ3D output and for WIN3D frames where the cache is
  // being rebuilt (see the "if (!skipImmediateTreeRender)" block in
  // draw()) - this method only ever feeds the cache, never the live frame
  // it's built on, so a mistake here can't show up until the *next* frame.
  // Caps how many quads a single chunk shape accumulates before being
  // flushed and replaced by a fresh one - bounds each chunk's own vertex
  // buffer regardless of how many trees are in the scene, instead of one
  // shape holding every tree (a single huge, doubling-reallocated buffer
  // is its own OOM risk for a large enough forest, independent of the
  // GLU-tessellation one QUADS mode already avoids - see faces.pde's own
  // chunking fix, added for the same reason after a large OBJ import).
  final int WIN3D_CACHE_CHUNK_QUADS = 10000;

  PShape win3DCache_quadsChunk = null;
  int win3DCache_quadsChunkCount = 0;

  void flushQuadsChunk (PShape group) {
    if (this.win3DCache_quadsChunk != null) {
      this.win3DCache_quadsChunk.endShape();
      group.addChild(this.win3DCache_quadsChunk);
      this.win3DCache_quadsChunk = null;
      this.win3DCache_quadsChunkCount = 0;
    }
  }

  PShape build_win3DCache () {

    // A GROUP of bounded-size QUADS chunks for every tree combined - not
    // one createShape() per quad (plain beginShape(), no primitive type,
    // is generic POLYGON mode, GLU-tessellated and retained per shape -
    // ~1,000+ quads per tree was enough individually-tessellated shapes
    // to exhaust the heap at a few hundred trees), and not one single
    // unbounded QUADS shape either (see WIN3D_CACHE_CHUNK_QUADS's own
    // comment). QUADS is a fixed-topology primitive Processing can
    // rasterize directly, no GLU tessellation needed - the same trick
    // earth3D.pde's sphere already uses for its own single-shape mesh.
    PShape group = createShape(GROUP);
    this.win3DCache_quadsChunk = null;
    this.win3DCache_quadsChunkCount = 0;

    this.win3DCache_modelPointsX = new ArrayList<Float>();
    this.win3DCache_modelPointsY = new ArrayList<Float>();
    this.win3DCache_modelPointsZ = new ArrayList<Float>();
    this.win3DCache_modelFaces = new ArrayList<int[]>();

    for (int f = 0; f < this.num; f++) {

      int n = this.getType(f);
      if (n != 0) continue; // mirrors draw()'s own "if (n == 0)" gate

      float x = this.getX(f);
      float y = this.getY(f);
      float z = this.getZ(f);

      // Same phaseRatioScaledRadius() as draw()'s own rad - this is a
      // parallel port of that geometry (see this method's own leading
      // comment), so it has to stay in lockstep or the cached WIN3D
      // forest would drift out of sync with what draw() itself would
      // have rendered.
      float rad = this.phaseRatioScaledRadius(f);
      float rot = this.getRotation(f);

      int seed = this.getSeed(f);

      float trunkSize = this.getTrunkSize(f);

      this.leafSize    = this.getLeafSize(f);
      this.branchTilt  = this.getBranchTilt(f);
      this.branchTwist = this.getBranchTwist(f);
      this.branchRatio = this.getBranchRatio(f);
      this.treeBase    = this.getTreeBase(f);
      this.nStart      = this.getDegreeMax(f);

      float treeHeight0 = rad;
      float treeWidth0 = rad * trunkSize * 0.15;

      this.applySeedVariant(seed);

      PMatrix3D m = new PMatrix3D(); // identity - object space, camera applied separately by put_3DViewport()
      m.scale(overallScale * WIN3D.scale);
      m.translate(x, -y, z);
      m.rotateZ(rot);

      this.cacheBranch(group, m, treeWidth0, treeHeight0, this.nStart);
    }

    this.flushQuadsChunk(group);
    return group;
  }

  // Called by buildFaceGrid() (isIntersectedFaces.pde) to feed the
  // spatial raycasting grid every tree's geometry, reusing the same
  // object-space data already computed for win3DCache (same cacheBranch()/
  // cacheElement()/cacheTrunk()/cacheLeaf()/cacheLocalFace() pass) rather
  // than walking the recursive branch generator a second time. Valid
  // because buildFaceGrid() is only ever called outside the normal
  // per-frame draw() cycle (from ShadeViewport()/preBakeViewport()/
  // calculate_VertexSolar_array()), where WIN3D.graphics's matrix stack is
  // back at identity - the same starting point this PMatrix3D chain
  // already assumes - confirmed by renderFrame()'s own single matched
  // pushMatrix()/popMatrix() pair wrapping every normal frame's entire
  // drawSceneContents() call.
  void addToFaceGrid () {

    if (!this.win3DCache_isValid()) {
      this.win3DCache = this.build_win3DCache();
      this.win3DCache_recordState();
    }

    int offset = entirePointsX.size();

    int numPoints = this.win3DCache_modelPointsX.size();
    for (int p = 0; p < numPoints; p++) {
      entirePointsX.add(this.win3DCache_modelPointsX.get(p));
      entirePointsY.add(this.win3DCache_modelPointsY.get(p));
      entirePointsZ.add(this.win3DCache_modelPointsZ.get(p));
    }

    int numFaces = this.win3DCache_modelFaces.size();
    for (int fIdx = 0; fIdx < numFaces; fIdx++) {
      int[] localFace = this.win3DCache_modelFaces.get(fIdx);
      int[] newFace = new int[localFace.length];
      for (int s = 0; s < localFace.length; s++) {
        newFace[s] = localFace[s] + offset;
      }
      entireFaces.add(newFace);
    }
  }

  // Mirrors makeBranch(w,h,n) exactly, reading the same shared
  // this.branchTwist/branchTilt/branchRatio/treeBase/nStart fields.
  void cacheBranch (PShape group, PMatrix3D m, float w, float h, int n) {

    if (n > 0) {

      PMatrix3D m1 = m.get(); // clone - mirrors pushMatrix()
      m1.rotateZ(this.branchTwist * PI / 180.0); // mirrors twistBranch(branchTwist)

      if ((n == this.nStart) && (this.treeBase > 0.0)) {
        this.cacheElement(group, m1, w, h * this.treeBase, n);
      }
      this.cacheBranch(group, m1, w * this.branchRatio, h * this.branchRatio, n - 1);
      // m1 simply goes out of scope here - mirrors popMatrix()

      if (n != this.nStart) {
        PMatrix3D m2 = m.get(); // clone from the ORIGINAL m - mirrors the second, independent pushMatrix()
        m2.rotateZ(this.branchTwist * PI / 180.0);  // mirrors twistBranch(branchTwist)
        m2.rotateY(this.branchTilt * PI / 180.0);   // mirrors tiltBranch(branchTilt)
        this.cacheElement(group, m2, w, h, n);
        this.cacheBranch(group, m2, w * this.branchRatio, h * this.branchRatio, n - 1);
      }
    }
  }

  // Mirrors drawElement(w,h,n). Note the final translate is NOT scoped to a
  // clone - it mutates m in place, exactly like the original's un-scoped
  // WIN3D.graphics.translate(0,0,h) persists on the caller's matrix for
  // whatever cacheBranch() does next with this same m.
  void cacheElement (PShape group, PMatrix3D m, float w, float h, int n) {

    PMatrix3D mTrunk = m.get(); // clone - mirrors pushMatrix()
    mTrunk.translate(0, 0, 0.5 * h);
    this.cacheTrunk(group, mTrunk, w, h);
    // mTrunk discarded here - mirrors popMatrix()

    m.translate(0, 0, h); // mutates the caller's matrix - mirrors the original's unscoped translate()

    if (n == 1) {
      this.cacheLeaf(group, m);
    }
  }

  // Mirrors drawTrunk(w,h).
  void cacheTrunk (PShape group, PMatrix3D m, float w, float h) {

    for (int i = 0; i < this.elementSegments; i++) {

      float[][] localVerts = new float[4][3];

      for (int j = 0; j < 4; j++) {

        float u = 0;
        if ((j == 1) || (j == 2)) u = 1;

        float v = 0;
        if ((j == 2) || (j == 3)) v = 1;

        float T = w;
        if ((j == 2) || (j == 3)) T *= this.branchRatio; // for conic trunks

        localVerts[j][0] = T * cos((i + u) * TWO_PI / float(this.elementSegments));
        localVerts[j][1] = T * sin((i + u) * TWO_PI / float(this.elementSegments));
        localVerts[j][2] = h * (v - 0.5);
      }

      this.cacheLocalFace(group, m, localVerts, 127, 63, 0); // trunk color, matches drawTrunk()'s fill(127,63,0)
    }
  }

  // Mirrors drawLeaf().
  void cacheLeaf (PShape group, PMatrix3D m) {

    if (this.leafSize > 0) {

      for (int i = 0; i < this.num_leaf_faces; i++) {

        float[][] localVerts = new float[4][3];

        for (int j = 0; j < 4; j++) {
          localVerts[j][0] = this.leaf_faces[i][j][0] * this.leafSize;
          localVerts[j][1] = this.leaf_faces[i][j][1] * this.leafSize;
          localVerts[j][2] = this.leaf_faces[i][j][2] * this.leafSize;
        }

        this.cacheLocalFace(group, m, localVerts, 63, 127, 0); // leaf color, matches drawLeaf()'s fill(63,127,0)
      }
    }
  }

  // Mirrors drawLocalFace()'s WIN3D-only branch: bakes local_vertices
  // through m (equivalent to WIN3D.graphics.vertex(x, -y, z) under the
  // current matrix stack) into a bounded-size chunk of group (see
  // WIN3D_CACHE_CHUNK_QUADS's own comment) - not its own child PShape
  // (that was the first OOM: generic beginShape() is GLU-tessellated and
  // retains real memory per shape, and this is called ~1,000+ times per
  // tree), and not a single unbounded shape either (that was the second
  // OOM, hit on a large imported OBJ - see faces.pde's own chunking fix).
  // localVerts is always exactly 4 points (a trunk ring segment or a
  // leaf's cube face), so this always emits exactly one quad - all 4
  // vertices into the same chunk, requested once up front so a flush
  // never splits a quad across two chunks.
  void cacheLocalFace (PShape group, PMatrix3D m, float[][] localVerts, int fr, int fg, int fb) {

    if ((this.win3DCache_quadsChunk == null) || (this.win3DCache_quadsChunkCount >= WIN3D_CACHE_CHUNK_QUADS)) {
      this.flushQuadsChunk(group);
      this.win3DCache_quadsChunk = createShape();
      this.win3DCache_quadsChunk.beginShape(QUADS);
      this.win3DCache_quadsChunk.noStroke();
    }
    PShape shape = this.win3DCache_quadsChunk;
    this.win3DCache_quadsChunkCount++;

    PVector src = new PVector();
    PVector dst = new PVector();
    PVector srcRaw = new PVector();
    PVector dstRaw = new PVector();

    int[] newFace = new int[localVerts.length];
    float invScale = 1.0 / (overallScale * WIN3D.scale);

    for (int j = 0; j < localVerts.length; j++) {
      src.set(localVerts[j][0], -localVerts[j][1], localVerts[j][2]); // mirrors vertex(x, -y, z)
      m.mult(src, dst);
      shape.fill(fr, fg, fb);
      shape.vertex(dst.x, dst.y, dst.z);

      // entirePointsX/Y/Z (see addToFaceGrid() and faces.pde's own
      // TypeWindow.RENDER branch) take the RAW (non-negated) local y and
      // negate the Y *output* instead - not the same transform as
      // negating y on the *input* the way the vertex(x,-y,z) convention
      // above does once any rotation is in the chain (this PMatrix3D's
      // rotateZ/rotateY calls, from the tree's own rot plus every
      // branch's twist/tilt). So this is a second, independent multiply
      // with un-flipped y, matching that exact convention - not a reuse
      // of dst above. Divided back out of the overallScale*WIN3D.scale
      // this chain applied first/outermost (see build_win3DCache()'s own
      // m.scale(...) call) to recover the raw model-space coordinate.
      srcRaw.set(localVerts[j][0], localVerts[j][1], localVerts[j][2]);
      m.mult(srcRaw, dstRaw);

      newFace[j] = this.win3DCache_modelPointsX.size();
      this.win3DCache_modelPointsX.add(dstRaw.x * invScale);
      this.win3DCache_modelPointsY.add(-dstRaw.y * invScale);
      this.win3DCache_modelPointsZ.add(dstRaw.z * invScale);
    }
    this.win3DCache_modelFaces.add(newFace);
  }


  void makeBranch(float w, float h, int n) {

    // Note: this is a recursive function.

    if (n > 0) {

      WIN3D.graphics.pushMatrix();
      this.twistBranch(this.branchTwist);
      if ((n == this.nStart) && (this.treeBase > 0.0)) {
        this.drawElement(w, h * this.treeBase, n);
      }
      this.makeBranch(w * this.branchRatio, h * this.branchRatio, n - 1);
      WIN3D.graphics.popMatrix();

      if (n != this.nStart) {
        WIN3D.graphics.pushMatrix();
        this.twistBranch(this.branchTwist);
        this.tiltBranch(this.branchTilt);
        this.drawElement(w, h, n);
        this.makeBranch(w * this.branchRatio, h * this.branchRatio, n - 1);
        WIN3D.graphics.popMatrix();
      }

    }
  }




  void twistBranch (float angle) {

    WIN3D.graphics.rotateZ(angle * PI / 180.0);
  }


  void tiltBranch (float angle) {

    WIN3D.graphics.rotateY(angle * PI / 180.0);
  }


  void drawElement(float w, float h, int n) {

    WIN3D.graphics.pushMatrix();
    WIN3D.graphics.translate(0, 0, 0.5 * h);

    this.drawTrunk(w, h);

    WIN3D.graphics.popMatrix();

    WIN3D.graphics.translate(0, 0, h);

    if (n == 1) {
      this.drawLeaf();
    }
  }


  float[][][] leaf_faces = {{{-1,-1,-1}, { 1,-1,-1}, { 1, 1,-1}, {-1, 1,-1}},
                            {{-1,-1, 1}, { 1,-1, 1}, { 1, 1, 1}, {-1, 1, 1}},
                            {{-1,-1,-1}, { 1,-1,-1}, { 1,-1, 1}, {-1,-1, 1}},
                            {{ 1,-1,-1}, { 1, 1,-1}, { 1, 1, 1}, {-1, 1, 1}},
                            {{-1,-1,-1}, {-1, 1,-1}, {-1, 1, 1}, {-1,-1, 1}},
                            {{ 1,-1,-1}, { 1, 1,-1}, { 1, 1, 1}, { 1,-1, 1}}};

  int num_leaf_faces = leaf_faces.length;

  float[][] local_vertices = new float[4][3];

  void drawLeaf() {

    if (leafSize > 0) {

      WIN3D.graphics.fill(63, 127, 0);
      WIN3D.graphics.noStroke();

      for (int i = 0; i < num_leaf_faces; i++) {

        for (int j = 0; j < 4; j++) {

          this.local_vertices[j][0] = this.leaf_faces[i][j][0] * leafSize;
          this.local_vertices[j][1] = this.leaf_faces[i][j][1] * leafSize;
          this.local_vertices[j][2] = this.leaf_faces[i][j][2] * leafSize;
        }

        this.drawLocalFace("Leaf");
      }
    }
  }


  void drawTrunk(float w, float h) {

    WIN3D.graphics.fill(127, 63, 0);
    WIN3D.graphics.noStroke();

    for (int i = 0; i < this.elementSegments; i++) {

      for (int j = 0; j < 4; j++) {

        float u = 0;
        if ((j == 1) || (j == 2)) u = 1;

        float v = 0;
        if ((j == 2) || (j == 3)) v = 1;

        float T = w;
        if ((j == 2) || (j == 3)) T *= this.branchRatio; // for conic trunks

        this.local_vertices[j][0] = T * cos((i + u) * TWO_PI / float(this.elementSegments));
        this.local_vertices[j][1] = T * sin((i + u) * TWO_PI / float(this.elementSegments));
        this.local_vertices[j][2] = h * (v - 0.5);
      }

      this.drawLocalFace("Trunk");
    }
  }


  void drawLocalFace(String whichPart) {

    float[][] subFace = new float[this.local_vertices.length][3];

    if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.beginShape();
    }

    for (int j = 0; j < this.local_vertices.length; j++) {

      float u = 0;
      if ((j == 1) || (j == 2)) u = 1;

      float v = 0;
      if ((j == 2) || (j == 3)) v = 1;

      float x = this.local_vertices[j][0];
      float y = this.local_vertices[j][1];
      float z = this.local_vertices[j][2];

      if (target_window == TypeWindow.WIN3D) {
        WIN3D.graphics.vertex(x, -y, z);
      }


      if (target_window == TypeWindow.SHADOW) {
        subFace[j][0] =  WIN3D.graphics.modelX(x,y,z) / (overallScale * WIN3D.scale);
        subFace[j][1] = -WIN3D.graphics.modelY(x,y,z) / (overallScale * WIN3D.scale);
        subFace[j][2] =  WIN3D.graphics.modelZ(x,y,z) / (overallScale * WIN3D.scale);
      }

      if (target_window == TypeWindow.OBJ3D) {

        if (_turn == 1) {

          OBJprintVertex(WIN3D.graphics.modelX(x,y,z) / (overallScale * WIN3D.scale),
                                      -WIN3D.graphics.modelY(x,y,z) / (overallScale * WIN3D.scale),
                                       WIN3D.graphics.modelZ(x,y,z) / (overallScale * WIN3D.scale));

        }

        if (_turn == 2) {

          OBJprintVtexture(u, v, 0);
        }

      }
    }

    if (target_window == TypeWindow.OBJ3D) {
      if (_turn == 3) {

        num_vertices_added += 4;

        String n1_txt = nf(obj_lastVertexNumber + num_vertices_added - 3, 0);
        String n2_txt = nf(obj_lastVertexNumber + num_vertices_added - 2, 0);
        String n3_txt = nf(obj_lastVertexNumber + num_vertices_added - 1, 0);
        String n4_txt = nf(obj_lastVertexNumber + num_vertices_added - 0, 0);

        String m1_txt = nf(obj_lastVtextureNumber + num_vertices_added - 3, 0);
        String m2_txt = nf(obj_lastVtextureNumber + num_vertices_added - 2, 0);
        String m3_txt = nf(obj_lastVtextureNumber + num_vertices_added - 1, 0);
        String m4_txt = nf(obj_lastVtextureNumber + num_vertices_added - 0, 0);

        if (User3D.exporterMaintainPolygons == 0) {
          obj_lastGroupNumber += 1;
          objOutput.println("g Tree3D_" + whichPart + "_" + nf(tree_id, 0));
        }

        if (User3D.exporterMaterialLibrary) {
          objOutput.println("usemtl Tree3D_" + whichPart);
        }

        obj_lastFaceNumber += 1;
        objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n2_txt + "/" + m2_txt + " " + n3_txt + "/" + m3_txt + " " + n4_txt + "/" + m4_txt);

      }

    }




    if (target_window == TypeWindow.SHADOW) {

      float[][] subFace_Rotated = subFace;

      // Every section stores X/Y/Z as a plain WORLD position added
      // AFTER rotation (sections.pde) - see faces.pde's own
      // castShadows() for the identical conversion.
      float depthOffset = arbitrarySection_rotateWorldToLocal(allSolarImpacts.X, allSolarImpacts.Y, allSolarImpacts.Z, allSolarImpacts.rotX, allSolarImpacts.rotY, allSolarImpacts.rotZ)[2];

      for (int s = 0; s < subFace_Rotated.length; s++) {
        // Every section is the same arbitrary-orientation shape now -
        // always rotate into its local frame (arbitrarySection.pde).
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

        // x/y are already in the same local frame Shades_offsetX/Y is
        // (both rotated above/in castShadowsCurrentSection.pde), so no
        // further rotation is needed below.
        if (z >= 0) {

          SHADOW_graphics.vertex((x - Shades_offsetX) * Shades_scaleX, -(y - Shades_offsetY) * Shades_scaleY);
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

            SHADOW_graphics.vertex((x_trim - Shades_offsetX) * Shades_scaleX, -(y_trim - Shades_offsetY) * Shades_scaleY);
          }

          float z_next = subFace_Rotated[s_next][2] - depthOffset;
          float x_next = subFace_Rotated[s_next][0] - z_next * SunR_Rotated[1] / SunR_Rotated[3];
          float y_next = subFace_Rotated[s_next][1] - z_next * SunR_Rotated[2] / SunR_Rotated[3];

          if (z_next > 0) {
            float ratio = z_next / (z_next - z);

            float x_trim = x_next * (1 - ratio) + x * ratio;
            float y_trim = y_next * (1 - ratio) + y * ratio;

            SHADOW_graphics.vertex((x_trim - Shades_offsetX) * Shades_scaleX, -(y_trim - Shades_offsetY) * Shades_scaleY);
          }
        }
      }

      SHADOW_graphics.endShape(CLOSE);
    }



    if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.endShape(CLOSE);
    }
  }






  float[] intersect (float[] ray_pnt, float[] ray_dir) {

    float[] ray_normal = funcs.vec3_unit(ray_dir);

    float[][] hitPoint = new float [this.Faces.length][4];

    for (int f = 0; f < this.Faces.length; f++) {
      java.util.Arrays.fill(hitPoint[f], FLOAT_undefined);
    }

    for (int f = 0; f < this.Faces.length; f++) {

      int n = this.Faces[f].length;

      float X_intersect = FLOAT_undefined;
      float Y_intersect = FLOAT_undefined;
      float Z_intersect = FLOAT_undefined;
      float dist2intersect = FLOAT_undefined;

      boolean InPoly = false;

      float[] A = this.Vertices[this.Faces[f][0]];
      float[] B = this.Vertices[this.Faces[f][1]];
      float[] C = this.Vertices[this.Faces[f][n - 2]];
      float[] D = this.Vertices[this.Faces[f][n - 1]];

      float[] AC = funcs.vec3_diff(A, C);
      float[] BD = funcs.vec3_diff(B, D);

      float[] face_norm = funcs.vec3_cross(AC, BD);

      float face_offset = 0.25 * ((A[0] + B[0] + C[0] + D[0]) * face_norm[0] + (A[1] + B[1] + C[1] + D[1]) * face_norm[1] + (A[2] + B[2] + C[2] + D[2]) * face_norm[2]);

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

          InPoly = funcs.isInside_Rectangle(P, A, B, C);
        }
      }

      if (InPoly) {
        hitPoint[f][0] = X_intersect;
        hitPoint[f][1] = Y_intersect;
        hitPoint[f][2] = Z_intersect;
        hitPoint[f][3] = dist2intersect;
      }

    }

    float[] return_point = {-1, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};

    float pre_dist = FLOAT_undefined;

    for (int f = 0; f < this.Faces.length; f++) {

      if (pre_dist > hitPoint[f][3]) {

        pre_dist = hitPoint[f][3];

        return_point[0] = f;
        return_point[1] = hitPoint[f][0];
        return_point[2] = hitPoint[f][1];
        return_point[3] = hitPoint[f][2];
        return_point[4] = hitPoint[f][3];
      }

    }

    return return_point;
  }











  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);

    int ni = this.num;
    XML_setInt(parent, "ni", ni);
    for (int i = 0; i < ni; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);

      XML_setInt(child, "type", getType(i));
      XML_setInt(child, "seed", getSeed(i));
      XML_setInt(child, "degreeMax", getDegreeMax(i));
      XML_setString(child, "extraParams", this.getExtraParams(i));
      XML_setInt(child, "visibility", this.getVisibility(i));
      XML_setFloat(child, "phaseRatio", this.getPhaseRatio(i));


      String txt = "";
      txt += nf(this.getX(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getY(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getZ(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getScale(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getRotation(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getBranchTilt(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getBranchTwist(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getBranchRatio(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getTreeBase(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getTrunkSize(i), 0, 4).replace(",", "."); // <<<<
      txt += ",";
      txt += nf(this.getLeafSize(i), 0, 4).replace(",", "."); // <<<<

      XML_setContent(child, txt);
    }

    XML_setBoolean(parent, "displayAll", this.displayAll);
    XML_setBoolean(parent, "displayLeaves", this.displayLeaves);
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {

      this.setType(i, children[i].getInt("type"));
      this.setSeed(i, children[i].getInt("seed"));
      this.setDegreeMax(i, children[i].getInt("degreeMax"));
      // Falls back to "" (this field's own "nothing here" default) for a
      // save file written before extraParams existed at all - see the
      // 3-arg XML_getString() overload's own comment (xmlHelpers.pde).
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
      // Falls back to 1 (visible) for a save file written before
      // visibility existed on this class at all - same reasoning as
      // extraParams' own fallback just above.
      this.setVisibility(i, children[i].getInt("visibility", 1));
      // Falls back to 1 (complete) for a save file written before
      // phaseRatio existed on this class at all - same reasoning as
      // visibility's own fallback just above.
      this.setPhaseRatio(i, children[i].getFloat("phaseRatio", 1));

      String txt = XML_getContent(children[i]);
      String[] parts = split(txt, ",");

      this.setX(i, float(parts[0]));
      this.setY(i, float(parts[1]));
      this.setZ(i, float(parts[2]));
      this.setScale(i, float(parts[3]));
      this.setRotation(i, float(parts[4]));
      this.setBranchTilt(i, float(parts[5]));
      this.setBranchTwist(i, float(parts[6]));
      this.setBranchRatio(i, float(parts[7]));
      this.setTreeBase(i, float(parts[8]));
      this.setTrunkSize(i, float(parts[9]));
      this.setLeafSize(i, float(parts[10]));

    }

    this.displayAll = XML_getBoolean(parent, "displayAll");
    this.displayLeaves = XML_getBoolean(parent, "displayLeaves");
  }

}

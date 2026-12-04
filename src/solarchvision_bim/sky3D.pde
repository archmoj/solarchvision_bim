class Sky3D {

  final static String CLASS_STAMP = "sky3D";

  boolean displaySurface = true;

  // Real night-sky photo backdrop, shown in place of the plain flat
  // nightFlatColor whenever skyIsBlack() is true and a flat (non-
  // solar-shaded) draw is happening - cacheWriteDomeFlat() below picks
  // between the two. Rotates with real sidereal motion - see
  // equatorialOf()/starsTextureLonLat() below - rather than being
  // locked to the dome's own fixed vertex directions, so the sky
  // visibly turns around a fixed celestial pole over the course of a
  // night, the same way it does for real. Only this flat/night branch
  // is touched by any of that - the shaded solar-palette branch
  // (cacheWriteFaceWIN3DShaded) still works off the dome's own
  // unrotated vertex positions, exactly as before, so none of this
  // affects diffuse solar calculations.
  boolean displayStarsTexture = true;
  String Filename;
  PImage Map;

  // Fixed, decorative tilt applied to the night-sky texture's own
  // mapping (see starsTextureLonLat() below) - NOT a real galactic<->
  // equatorial coordinate transform, just a single fixed rotation so
  // the texture's own Milky Way band crosses the sky at roughly the
  // real ~60 degree angle the galactic plane makes with the ecliptic/
  // celestial equator, rather than running flat along the equator (the
  // default outcome of mapping declination/hour-angle straight onto
  // the texture with no tilt at all). This texture ships with no real
  // alignment data of its own (see starsTextureLonLat()'s own header
  // comment), so, same as the old Starfield3D's own bandTilt/bandPhase
  // constants, this is a fixed, documented, deliberately approximate
  // choice around one arbitrary axis, not a rigorous astronomical fit.
  final static float STARS_TEXTURE_TILT_DEG = 60.2;

  void load_images () {
    if (this.Filename != null) this.Map = loadImage(this.Filename);
  }

  int displayTessellation = 3;

  float radius = 50000; //10km:Troposphere 25km:Ozone layer 100km:Karman line.
  final float scale = 1.1; // to avoid the low res inset mesh intersect with other objects

  int activeColorScaleIndex = 18; //-1; //7; //8;
  int activeColorScaleDirection = 1; //-1;
  float activeColorScaleFactor = 0.5; //1; //0.25;
  int passiveColorScaleIndex = 18;
  int passiveColorScaleDirection = -1;
  float passiveColorScaleFactor = 0.25;

  // --- WIN3D retained-mode cache -------------------------------------------
  // The existing cachedSubFacesByFace below already avoids re-subdividing
  // the dome's geometry every frame, but drawWIN3D() still re-issued every
  // face/subFace to WIN3D.graphics as a fresh beginShape()/vertex()/
  // endShape() on every redraw - including every pure camera move, which
  // changes nothing here (position, tessellation, shading and palette are
  // all camera-independent). Same fix as faces.pde/model1Ds.pde: build a
  // PShape once and reuse it. winCacheGeneration is bumped at the end of
  // calculateGlobalSolarArray.pde, since that's what actually changes
  // the per-vertex colors in shaded mode (SHADE.vertexRender_Global_Solar)
  // without going through any of the scalar knobs tracked below - the
  // same reason faces.pde's own cache bumps the same kind of counter
  // there. Palette/shading-mode knobs are scattered across ValueModifier.
  // pde/uiRollout.pde the same way faces.pde's were, so PAL_type/
  // direction/multiplier (already resolved by activePalette() before
  // drawWIN3D() is even called) are compared directly instead of chasing
  // every place impactTypeIndex or the colorScale fields above can change.
  int winCacheGeneration = 0;

  PShape win3DCache = null;
  int win3DCache_builtGeneration = -1;
  int win3DCache_shadingMode = -1;
  int win3DCache_displayTessellation = -1;
  float win3DCache_radius = Float.NaN;
  int win3DCache_PAL_type = -1;
  int win3DCache_PAL_direction = 0;
  float win3DCache_PAL_multiplier = -1;
  int win3DCache_impactDisplayDay = Integer.MIN_VALUE;

  // Only matters for cacheWriteDomeFlat() (below) - the shaded branch
  // (SHADE.vertexRender_Global_Solar) already derives its per-vertex
  // colors from the actual sun position via calculate_GlobalSolar_array.
  // pde's own recompute, which bumps winCacheGeneration above. The flat
  // branch has no such trigger of its own, so skyIsBlack() (below) has
  // to be part of this cache's own key too, or switching from day to
  // night (or in/out of the atmosphere - same method, see its own
  // comment) via Alt+arrow/the command line/a camera move would leave
  // the dome showing the wrong flat color until something else happened
  // to invalidate the cache for an unrelated reason.
  boolean win3DCache_skyIsBlack = false;
  boolean win3DCache_displayStarsTexture = true;

  // Only actually matters while the night-texture branch is in play
  // (cacheWriteFaceWIN3DNightTexture's own per-vertex UV now depends
  // on SHADE_HOUR_ANGLE - see starsTextureLonLat()) - tracked
  // unconditionally anyway, same as skyIsBlack()/displayStarsTexture
  // above, rather than only when useTexture is true, to keep this key
  // simple; harmless the rest of the time; the shaded branch already
  // has its own PAL_*-driven invalidation whenever the hour changes.
  int win3DCache_starsTextureHourAngle = Integer.MIN_VALUE;

  boolean win3DCache_isValid (int PAL_type, int PAL_direction, float PAL_multiplier) {
    return this.win3DCache != null &&
      this.win3DCache_builtGeneration     == this.winCacheGeneration &&
      this.win3DCache_shadingMode         == WIN3D.shadingMode &&
      this.win3DCache_displayTessellation == this.displayTessellation &&
      this.win3DCache_radius              == this.radius &&
      this.win3DCache_PAL_type            == PAL_type &&
      this.win3DCache_PAL_direction       == PAL_direction &&
      this.win3DCache_PAL_multiplier      == PAL_multiplier &&
      this.win3DCache_impactDisplayDay    == impactDisplayDay &&
      this.win3DCache_skyIsBlack          == this.skyIsBlack() &&
      this.win3DCache_displayStarsTexture == this.displayStarsTexture &&
      this.win3DCache_starsTextureHourAngle == SHADE_HOUR_ANGLE;
  }

  void win3DCache_recordState (int PAL_type, int PAL_direction, float PAL_multiplier) {
    this.win3DCache_builtGeneration     = this.winCacheGeneration;
    this.win3DCache_shadingMode         = WIN3D.shadingMode;
    this.win3DCache_displayTessellation = this.displayTessellation;
    this.win3DCache_radius              = this.radius;
    this.win3DCache_PAL_type            = PAL_type;
    this.win3DCache_PAL_direction       = PAL_direction;
    this.win3DCache_PAL_multiplier      = PAL_multiplier;
    this.win3DCache_impactDisplayDay    = impactDisplayDay;
    this.win3DCache_skyIsBlack          = this.skyIsBlack();
    this.win3DCache_displayStarsTexture = this.displayStarsTexture;
    this.win3DCache_starsTextureHourAngle = SHADE_HOUR_ANGLE;
  }

  // Whether the Sun is at or below the horizon right now - same
  // SHADE_DATE_ANGLE/SHADE_HOUR_ANGLE this class's own sibling sun3D.pde
  // already uses for the live view's actual sun position (its own SunR),
  // and the same <= 0 threshold shadeViewport3D.pde's own sunIsBelowHorizon
  // uses for the shaded-viewport preview. A small, cheap call (funcs.
  // SunPosition, not the heavier SunPositionRadiation) - fine to call
  // from all three of its own call sites below rather than caching the
  // result in a local, since none of them share a parameter chain simple
  // enough to just pass it through.
  boolean sunIsBelowHorizon () {
    float[] SunR = funcs.SunPosition(((float) STATION.getLatitude()), SHADE_DATE_ANGLE, SHADE_HOUR_ANGLE);
    return SunR[3] <= 0;
  }

  // Whether the camera's own real-world position (WIN3D.cameraPositionScaled() -
  // already in this class's own real units, same as radius above, not
  // WIN3D's screen-pixel scale) currently sits beyond this dome's own
  // radius altogether - once out here there's no atmosphere left between
  // the camera and whatever it's looking at, so the sky reads as black
  // the same way it does at night, regardless of where the Sun actually
  // is. transform_3DViewport() (viewport3D.pde) recomputes cameraX/Y/Z
  // every frame, before this dome (or Sun3D/Moon3D) ever draws, so this
  // is always checking the current frame's real camera position, not a
  // stale one.
  boolean cameraIsOutsideAtmosphere () {
    float[] cam = WIN3D.cameraPositionScaled();
    float camDistanceSq = cam[0] * cam[0] + cam[1] * cam[1] + cam[2] * cam[2];
    return camDistanceSq > this.radius * this.radius;
  }

  // Whether the sky should read as plain black right now - either the
  // Sun's below the horizon, or the camera's own position has left the
  // atmosphere outright (cameraIsOutsideAtmosphere() above) - the single
  // combined source of truth currentFlatColor() (below) and moon3D.pde's
  // own halfSkyColor()/vertexColor()/brightness computation all share,
  // so none of them can drift out of sync over which one it is.
  boolean skyIsBlack () {
    return this.sunIsBelowHorizon() || this.cameraIsOutsideAtmosphere();
  }

  float inclinationStep;
  float orientationStep;
  int inclinationCount;
  int orientationCount;

  float calculatedResolution = 2.5; //1, 2.5, 5

  boolean shouldDraw (int target_window) {
    if (!this.displaySurface) return false;
    if (target_window == TypeWindow.STUDY) return false;
    if (target_window == TypeWindow.WORLD) return false;
    return true;
  }

  float[] activePalette () {
    int type = 0;
    int direction = 1;
    float multiplier = 1;
    if (WIN3D.impactTypeIndex == Impact_ACTIVE) {
      type = this.activeColorScaleIndex;
      direction = this.activeColorScaleDirection;
      multiplier = this.activeColorScaleFactor;
    }
    if (WIN3D.impactTypeIndex == Impact_PASSIVE) {
      type = this.passiveColorScaleIndex;
      direction = this.passiveColorScaleDirection;
      multiplier = this.passiveColorScaleFactor;
    }
    return new float[] { type, direction, multiplier };
  }

  // This dome is a faceted (flat-triangle/quad) approximation of a
  // sphere, not a true sphere: every VERTEX is normalized onto the
  // unit sphere by computeTessellatedSubFaces() (vec3_unit), but a
  // flat face's own interior - its centroid in particular - sits
  // strictly closer to the origin than that, since a chord/flat patch
  // through points on a sphere always dips inward between them. Any
  // other celestial content meant to render as sitting "inside" this
  // dome (AllPlanets3D, at least - Sun3D/Moon3D have their
  // own fitInSkyDome scheme) has to stay inside the WORST-CASE dip,
  // not just inside the vertex sphere itself, or it can poke through
  // the dome's own mesh at exactly the directions where the camera
  // looks toward a face's middle rather than toward a vertex - worse
  // at coarse tessellation (a bigger per-face angular span dips
  // further), effectively negligible at fine tessellation. Cached by
  // this.displayTessellation alone (the actual per-face geometry
  // doesn't depend on radius or scale, only on how finely each base
  // face is subdivided), and computed from the SAME cached subFaces
  // getTessellatedSubFaces() already builds for drawing, not a
  // separate recomputation.
  float cachedMinCentroidFactor = Float.NaN;
  int cachedMinCentroidFactorTessellation = -1;

  float minCentroidFactor () {
    if ((this.cachedMinCentroidFactorTessellation == this.displayTessellation) && !Float.isNaN(this.cachedMinCentroidFactor)) {
      return this.cachedMinCentroidFactor;
    }

    float minCentroidMag = 1.0; // unit-sphere vertices, so no centroid can ever exceed this
    for (int f = 0; f < skyFaces.length; f++) {
      float[][][] subFaces = getTessellatedSubFaces(f, this.displayTessellation);
      for (int n = 0; n < subFaces.length; n++) {
        float[][] subFace = subFaces[n];
        float cx = 0, cy = 0, cz = 0;
        for (int j = 0; j < subFace.length; j++) {
          cx += subFace[j][0];
          cy += subFace[j][1];
          cz += subFace[j][2];
        }
        cx /= subFace.length; cy /= subFace.length; cz /= subFace.length;
        float cmag = sqrt(cx*cx + cy*cy + cz*cz);
        if (cmag < minCentroidMag) minCentroidMag = cmag;
      }
    }

    this.cachedMinCentroidFactor = minCentroidMag;
    this.cachedMinCentroidFactorTessellation = this.displayTessellation;
    return minCentroidMag;
  }

  // The real-units distance from the origin to this dome's own worst-
  // case (closest-to-camera) point, at the CURRENT radius/scale/
  // tessellation - minCentroidFactor() is a unit-sphere ratio, this is
  // that same dip expressed in this class's own real units (same
  // convention cameraIsOutsideAtmosphere()'s own comment documents for
  // radius itself), ready to convert to render-space world units with
  // a plain "* WIN3D.scale", the same way this class's own vertices do.
  float minSurfaceRadius () {
    return this.radius * this.scale * this.minCentroidFactor();
  }

  void draw (int target_window) {
    if (!shouldDraw(target_window)) return;

    float[] palette = activePalette();
    int PAL_type = int(palette[0]);
    int PAL_direction = int(palette[1]);
    float PAL_multiplier = palette[2];

    if (target_window == TypeWindow.OBJ3D) {
      drawOBJ(PAL_type, PAL_direction, PAL_multiplier);
    }
    if (target_window == TypeWindow.WIN3D) {
      drawWIN3D(PAL_type, PAL_direction, PAL_multiplier);
    }
  }

  void drawOBJ (int PAL_type, int PAL_direction, float PAL_multiplier) {
    boolean shaded = (WIN3D.shadingMode == SHADE.Global_Solar) || (WIN3D.shadingMode == SHADE.Vertex_Solar);
    if (!shaded) return; // sky isn't exported to OBJ except under solar shading

    String the_filename = "";
    if (User3D.exporterMaterialLibrary) {
      the_filename = "skyPatternPalette.bmp";
      String texturePath = Folder_Export3D + "/" + Subfolder_exportMaps + the_filename;
      writeSkyPatternMaterial(PAL_type, the_filename, texturePath);
    }

    obj_lastGroupNumber += 1;
    objOutput.println("g skyPattern");
    if (User3D.exporterMaterialLibrary) {
      objOutput.println("usemtl " + the_filename.replace('.', '_'));
    }

    num_vertices_added = 0;

    for (int _turn = 1; _turn < 4; _turn++) {
      for (int f = 0; f < skyFaces.length; f++) {
        float[][][] subFaces = getTessellatedSubFaces(f, this.displayTessellation);
        for (int n = 0; n < subFaces.length; n++) {
          writeFaceOBJ(subFaces[n], _turn, PAL_type, PAL_direction, PAL_multiplier);
        }
      }
    }

    obj_lastVertexNumber += num_vertices_added;
    obj_lastVtextureNumber += num_vertices_added;
  }

  void writeSkyPatternMaterial (int PAL_type, String filename, String texturePath) {
    println("Saving texture:", texturePath);

    int resX = User3D.exporterColorScaleResolution;
    int resY = User3D.exporterColorScaleResolution / 16;
    PImage palette_Texture = createImage(resX, resY, ARGB);
    palette_Texture.loadPixels();
    for (int np = 0; np < (resX * resY); np++) {
      int Image_X = np % resX;
      float val = (Image_X / (0.5 * resX)) - 1;
      float u = 0.5 + val;
      if (WIN3D.impactTypeIndex == Impact_ACTIVE) u = 0.5 + 0.5 * val;
      float[] COL = PAINT.getColorStyle(PAL_type, u);
      palette_Texture.pixels[np] = color(COL[1], COL[2], COL[3], COL[0]);
    }
    palette_Texture.updatePixels();
    palette_Texture.save(texturePath);

    String matName = filename.replace('.', '_');
    mtlOutput.println("newmtl " + matName);
    mtlOutput.println("\tilum 2");                    // 0:Color+Ambient off, 1:Color+Ambient on, 2:Highlight on, etc.
    mtlOutput.println("\tKa 1.000 1.000 1.000");      // ambient
    mtlOutput.println("\tKd 1.000 1.000 1.000");      // diffuse
    mtlOutput.println("\tKs 0.000 0.000 0.000");      // specular
    mtlOutput.println("\tNs 10.00");                  // 0-1000 specular exponent
    mtlOutput.println("\tNi 1.500");                  // 0.001-10 (glass:1.5) index of refraction
    mtlOutput.println("\td 1.000");                   // 0-1 transparency (d = 1 - Tr)
    mtlOutput.println("\tTr 1.000");                  // 0-1 transparency
    mtlOutput.println("\tTf 1.000 1.000 1.000");      // transmission filter
    mtlOutput.println("\tmap_Kd " + Subfolder_exportMaps + filename); // diffuse map
  }

  void writeFaceOBJ (float[][] subFace, int _turn, int PAL_type, int PAL_direction, float PAL_multiplier) {
    for (int s = 0; s < subFace.length; s++) {
      int s_next = (s + 1) % subFace.length;
      int s_prev = (s + subFace.length - 1) % subFace.length;

      float x = subFace[s][0] * this.radius * this.scale * WIN3D.scale;
      float y = subFace[s][1] * this.radius * this.scale * WIN3D.scale;
      float z = subFace[s][2] * this.radius * this.scale * WIN3D.scale;

      float u = SHADE.vertexU_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);

      if (_turn == 1) {
        OBJprintVertex(x, y, z);
      }
      if (_turn == 2) {
        float u1 = 0.5 * (u + 0.5);
        boolean solarShade = (WIN3D.shadingMode == SHADE.Global_Solar) || (WIN3D.shadingMode == SHADE.Vertex_Solar);
        if (solarShade && (WIN3D.impactTypeIndex == Impact_ACTIVE)) u1 = u;
        u1 = constrain(u1, 0.001, 0.999);
        OBJprintVtexture(u1, 0.5, 0);
      }
      if (_turn == 3) {
        num_vertices_added += 1;
      }
    }

    if (_turn == 3) {
      writeSkyPatternObjFace();
    }
  }

  void writeSkyPatternObjFace () {
    String n1_txt = nf(obj_lastVertexNumber + num_vertices_added - 3, 0);
    String n2_txt = nf(obj_lastVertexNumber + num_vertices_added - 2, 0);
    String n3_txt = nf(obj_lastVertexNumber + num_vertices_added - 1, 0);
    String n4_txt = nf(obj_lastVertexNumber + num_vertices_added - 0, 0);

    String m1_txt = nf(obj_lastVtextureNumber + num_vertices_added - 3, 0);
    String m2_txt = nf(obj_lastVtextureNumber + num_vertices_added - 2, 0);
    String m3_txt = nf(obj_lastVtextureNumber + num_vertices_added - 1, 0);
    String m4_txt = nf(obj_lastVtextureNumber + num_vertices_added - 0, 0);

    objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n4_txt + "/" + m4_txt + " " + n3_txt + "/" + m3_txt + " " + n2_txt + "/" + m2_txt);

    if (User3D.exporterDoubleSided) {
      obj_lastFaceNumber += 1;
      objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n2_txt + "/" + m2_txt + " " + n3_txt + "/" + m3_txt + " " + n4_txt + "/" + m4_txt);
    }
  }

  void drawWIN3D (int PAL_type, int PAL_direction, float PAL_multiplier) {
    if (!this.win3DCache_isValid(PAL_type, PAL_direction, PAL_multiplier)) {
      this.win3DCache = this.build_win3DCache(PAL_type, PAL_direction, PAL_multiplier);
      this.win3DCache_recordState(PAL_type, PAL_direction, PAL_multiplier);
    }

    // REPEAT, bracketed right around this one shape - see
    // cacheWriteFaceWIN3DNightTexture()'s own comment on why the dome's
    // real texture seam needs it - then back to the renderer's default
    // (CLAMP) immediately after, so this doesn't linger and affect any
    // other texture (a planet's own globe, say) drawn later into this
    // same WIN3D.graphics this frame.
    boolean usingStarsTexture = this.displayStarsTexture && this.skyIsBlack() && this.Map != null;
    if (usingStarsTexture) WIN3D.graphics.textureWrap(REPEAT);
    WIN3D.graphics.shape(this.win3DCache);
    if (usingStarsTexture) WIN3D.graphics.textureWrap(CLAMP);
  }

  // Rebuilds the cached dome. Same two branches, same math and same
  // per-vertex SHADE.vertexRender_Global_Solar() calls the old immediate-
  // mode writeFaceWIN3DShaded()/writeDomeFlat() used - just recorded into
  // PShape children of a GROUP instead of issued straight to
  // WIN3D.graphics. Only called from drawWIN3D() when win3DCache_isValid()
  // is false, never on a plain camera move.
  PShape build_win3DCache (int PAL_type, int PAL_direction, float PAL_multiplier) {

    // ONE shape, QUADS mode, for the whole dome - see model1Ds.pde's own
    // fix for why: plain beginShape() is generic POLYGON mode, GLU-
    // tessellated and retained per shape. skyFaces is always 4-vertex
    // (built as new int[...][4] in create3D.pde) and the tessellated
    // subfaces below are always exactly 4 vertices too, with no partial
    // quads in either branch, so QUADS mode is always valid.
    PShape shape = createShape();
    shape.beginShape(QUADS);
    shape.noStroke();

    boolean shaded = (WIN3D.shadingMode == SHADE.Global_Solar) || (WIN3D.shadingMode == SHADE.Vertex_Solar);

    if (!shaded && this.displayStarsTexture && this.Map == null) this.load_images();

    if (shaded) {
      for (int f = 0; f < skyFaces.length; f++) {
        float[][][] subFaces = getTessellatedSubFaces(f, this.displayTessellation);
        for (int n = 0; n < subFaces.length; n++) {
          cacheWriteFaceWIN3DShaded(shape, subFaces[n], PAL_type, PAL_direction, PAL_multiplier);
        }
      }
    } else {
      cacheWriteDomeFlat(shape);
    }

    shape.endShape();
    return shape;
  }

  void cacheWriteFaceWIN3DShaded (PShape shape, float[][] subFace, int PAL_type, int PAL_direction, float PAL_multiplier) {
    for (int s = 0; s < subFace.length; s++) {
      int s_next = (s + 1) % subFace.length;
      int s_prev = (s + subFace.length - 1) % subFace.length;

      float[] COL = SHADE.vertexRender_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
      shape.fill(COL[1], COL[2], COL[3], COL[0]);
      shape.vertex(subFace[s][0] * this.radius * this.scale * WIN3D.scale,
                    -subFace[s][1] * this.radius * this.scale * WIN3D.scale,
                    subFace[s][2] * this.radius * this.scale * WIN3D.scale);
    }
  }

  color flatColor = color(127, 191, 255);

  // Used instead of flatColor above whenever skyIsBlack() is true (the
  // Sun's below the horizon, or the camera's left the atmosphere - see
  // its own comment) - plain black, rather than some other shade of
  // blue, since there's no real "flat daytime sky color" left to
  // approximate either way.
  final color nightFlatColor = color(0);

  // Whichever of flatColor/nightFlatColor above actually represents the
  // sky right now - the single source of truth for "the sky's own flat
  // color", so this dome (cacheWriteDomeFlat() below) and anything else
  // that wants to blend with or tint towards the sky's color (moon3D.pde's
  // own halfSkyColor()/vertexColor()/brightness computation, e.g. - the
  // Moon's visible at night and from space far more than during an
  // ordinary daytime view, so it has every reason to track this the
  // same way the dome itself does) never drift out of sync with each
  // other over which flat color is "current".
  color currentFlatColor () {
    return this.skyIsBlack() ? this.nightFlatColor : this.flatColor;
  }

  void cacheWriteDomeFlat (PShape shape) {
    boolean useTexture = this.displayStarsTexture && this.skyIsBlack() && this.Map != null;

    if (useTexture) {
      float stationLat = ((float) STATION.getLatitude());
      shape.noTint();
      shape.texture(this.Map);
      for (int f = 0; f < skyFaces.length; f++) {
        float[][][] subFaces = getTessellatedSubFaces(f, this.displayTessellation);
        for (int n = 0; n < subFaces.length; n++) {
          cacheWriteFaceWIN3DNightTexture(shape, subFaces[n], stationLat, SHADE_HOUR_ANGLE);
        }
      }
      return;
    }

    color fillColor = this.currentFlatColor();
    for (int f = 0; f < skyFaces.length; f++) {
      shape.fill(fillColor); // same flat color regardless of shade mode here
      for (int j = 0; j < skyFaces[f].length; j++) {
        int vNo = skyFaces[f][j];
        shape.vertex(skyVertices[vNo][0] * this.radius * this.scale * WIN3D.scale,
                      -skyVertices[vNo][1] * this.radius * this.scale * WIN3D.scale,
                      skyVertices[vNo][2] * this.radius * this.scale * WIN3D.scale);
      }
    }
  }

  // Inverts the exact same (declination, hourAngle, latitude) ->
  // (x,y,z) transform functions.pde's own SunPosition() (and the now-
  // removed Starfield3D.positionOf(), same formula) uses, given one of
  // this dome's own FIXED vertex directions (x,y,z - these never move;
  // see computeTessellatedSubFaces()'s own vec3_unit call) and the
  // (effectively constant for a given project) station latitude:
  // returns the one (declination, hourAngle) pair that currently
  // projects onto that fixed direction. hourAngle here is the TRUE,
  // current hour angle - the exact quantity the old Starfield3D's own
  // hourAngleOffsetHours[i] + SHADE_HOUR_ANGLE used to compute - not
  // yet corrected for the live clock (starsTextureLonLat() below does
  // that). Derived by solving the forward formula's own
  // [z;-y] = [[-sin(lat),cos(lat)];[cos(lat),sin(lat)]] * [a;b] for its
  // inverse (an orthogonal matrix - its transpose IS its inverse),
  // then back out declination = asin(a) and hourAngle from
  // atan2(x, -b)/15 (the two terms cos(dec) scales both x and -b by,
  // so it cancels inside atan2 and never needs dividing out).
  float[] equatorialOf (float x, float y, float z, float stationLat) {
    float b = funcs.cos_ang(stationLat) * z - funcs.sin_ang(stationLat) * y;
    float declinationDeg = funcs.asin_ang(constrain(-(funcs.sin_ang(stationLat) * z + funcs.cos_ang(stationLat) * y), -1, 1));
    float hourAngleNowHours = funcs.atan2_ang(x, -b) / 15.0;
    return new float[]{declinationDeg, hourAngleNowHours};
  }

  // This texture's own final (longitude, latitude), in degrees, for
  // one fixed dome-vertex direction - the two effects layered in a
  // deliberate order:
  //
  // 1. REAL DIURNAL ROTATION: equatorialOf() above gives this fixed
  //    direction's current (declination, hourAngleNow) - subtracting
  //    the live hourAngleNow (the caller's own SHADE_HOUR_ANGLE)
  //    leaves a FIXED, time-invariant hourAngleOffset for this vertex,
  //    playing exactly the role a star's own fixed
  //    hourAngleOffsetHours[i] played for the old Starfield3D: a
  //    "sky-texel" coordinate, fixed in the sky's own rotating frame,
  //    not in this dome's fixed local-alt-az one. Re-deriving
  //    (declination, hourAngleOffset + hourAngleNow) back into a unit
  //    vector (eqX/eqY/eqZ below, in the standard RA/dec-style
  //    convention eqX=cos(dec)cos(lon), eqY=cos(dec)sin(lon),
  //    eqZ=sin(dec)) and sampling the texture from THAT instead of the
  //    raw fixed (x,y,z) is what makes the sky visibly turn over the
  //    course of a night: as hourAngleNow advances, a given vertex's
  //    hourAngleOffset is unchanged, so the eqX/eqY/eqZ fed into the
  //    texture lookup sweeps around the pole - the real diurnal
  //    motion, computed here instead of baked into a second geometry.
  //    At declination +-90 (the celestial pole) hourAngleOffset is
  //    degenerate (every hour angle maps to the same point) exactly
  //    the way a real pole does, so whatever texel sits there reads as
  //    a fixed "north star" regardless of the time of night - no
  //    special-casing needed, the same equirectangular pole-pinch any
  //    texture has at its poles.
  //
  // 2. FIXED DECORATIVE TILT: STARS_TEXTURE_TILT_DEG (this file's own
  //    header comment) rotates eqX/eqY/eqZ - the real, already time-
  //    corrected equatorial direction - about the X axis by one fixed,
  //    arbitrary angle, into this texture's OWN native frame. Applying
  //    it here, AFTER the real diurnal correction above rather than to
  //    the raw (x,y,z), keeps the diurnal motion itself exact; the
  //    tilt only changes where the texture's own band ends up relative
  //    to the (correctly rotating) equator, not how fast or around
  //    what point things turn.
  //
  // Working off the TESSELLATED subfaces (same ones
  // cacheWriteFaceWIN3DShaded uses), not the coarse base skyFaces -
  // longitude/latitude distort badly interpolated across a face as
  // large as this dome's own base icosahedron quads.
  float[] starsTextureLonLat (float x, float y, float z, float stationLat, float hourAngleNow) {
    float[] eq = equatorialOf(x, y, z, stationLat);
    float declinationDeg = eq[0];
    float hourAngleOffset = eq[1] - hourAngleNow;

    float eqX = funcs.cos_ang(declinationDeg) * funcs.cos_ang(hourAngleOffset * 15.0);
    float eqY = funcs.cos_ang(declinationDeg) * funcs.sin_ang(hourAngleOffset * 15.0);
    float eqZ = funcs.sin_ang(declinationDeg);

    float tiltY = eqY * funcs.cos_ang(STARS_TEXTURE_TILT_DEG) - eqZ * funcs.sin_ang(STARS_TEXTURE_TILT_DEG);
    float tiltZ = eqY * funcs.sin_ang(STARS_TEXTURE_TILT_DEG) + eqZ * funcs.cos_ang(STARS_TEXTURE_TILT_DEG);

    float lonDeg = funcs.atan2_ang(tiltY, eqX);
    float latDeg = funcs.asin_ang(constrain(tiltZ, -1, 1));
    return new float[]{lonDeg, latDeg};
  }

  // SEAM FIX, done relative to a FIXED reference (this face's own raw
  // longitudes, no per-face offset) rather than each quad's own first
  // vertex: an earlier version unwrapped relative to subFace[0]'s own
  // longitude (the same Earth3D.unwrapLon() trick earth3D.pde's own
  // texture mapping uses for the antimeridian), but that reference is
  // arbitrary and differs quad to quad, so neighboring quads along
  // almost any base-icosahedron-face boundary could independently
  // decide to wrap a SHARED vertex's longitude by a different multiple
  // of 360 - visible as thin seam lines along many base-face edges,
  // not just the texture's own true +-180 seam. Checking each quad's
  // own four RAW longitudes for a >180 spread (the standard fix for a
  // quad straddling an atan2 branch cut) and shifting only the
  // negative corners by +360 is deterministic from the raw longitude
  // values alone - two quads sharing a vertex that ISN'T near the true
  // seam always compute the same raw longitude for it and apply the
  // same (null) correction, so those boundaries line up exactly. Only
  // quads actually straddling the texture's own true seam still
  // disagree with their non-straddling neighbor there, which is why
  // drawWIN3D() also turns on REPEAT texture wrapping before drawing
  // this dome - an equirectangular sky photo's own left and right
  // edges are the same sky, so sampling past 0 or 1 there reads the
  // correct neighboring pixels instead of smearing the edge column,
  // and that one real seam all but disappears into the texture's own
  // starfield. This still works unchanged on top of starsTextureLonLat
  // ()'s now-rotating longitude - the straddle check only ever reads
  // this face's own four (already fully computed) longitudes, never
  // caring how they themselves were derived.
  void cacheWriteFaceWIN3DNightTexture (PShape shape, float[][] subFace, float stationLat, float hourAngleNow) {
    float[] lonDeg = new float[subFace.length];
    float[] latDeg = new float[subFace.length];
    float minLon = Float.MAX_VALUE, maxLon = -Float.MAX_VALUE;
    for (int s = 0; s < subFace.length; s++) {
      float[] ll = starsTextureLonLat(subFace[s][0], subFace[s][1], subFace[s][2], stationLat, hourAngleNow);
      lonDeg[s] = ll[0];
      latDeg[s] = ll[1];
      minLon = min(minLon, lonDeg[s]);
      maxLon = max(maxLon, lonDeg[s]);
    }
    boolean straddlesSeam = (maxLon - minLon) > 180;

    for (int s = 0; s < subFace.length; s++) {
      float lon = lonDeg[s];
      if (straddlesSeam && lon < 0) lon += 360;

      float u = (lon + 180) / 360.0;
      float v = 0.5 - (latDeg[s] / 180.0);

      shape.vertex(
        subFace[s][0] * this.radius * this.scale * WIN3D.scale,
        -subFace[s][1] * this.radius * this.scale * WIN3D.scale,
        subFace[s][2] * this.radius * this.scale * WIN3D.scale,
        u * this.Map.width,
        v * this.Map.height
      );
    }
  }

  // The tessellated sky-dome geometry (positions only) depends solely on
  // skyFaces/skyVertices/displayTessellation - never on the camera or on
  // sun/impact data. Previously it was rebuilt from scratch on every call
  // (i.e. every single rendered frame, including every frame of a mouse
  // drag or a held navigation key). Cache it per tessellation level instead.
  int cachedTessellationLevel = -1;
  float[][][][] cachedSubFacesByFace = null;

  // Call whenever skyFaces/skyVertices are rebuilt (e.g. re-creating the
  // sky dome geometry), since the cache above is otherwise only keyed on
  // the tessellation level and wouldn't notice the underlying mesh itself
  // changed.
  void invalidateTessellationCache () {
    this.cachedSubFacesByFace = null;
    this.winCacheGeneration++;
  }

  float[][][] getTessellatedSubFaces (int f, int tessellation) {
    if ((this.cachedSubFacesByFace == null) || (this.cachedTessellationLevel != tessellation)) {
      this.rebuildTessellationCache(tessellation);
    }

    return this.cachedSubFacesByFace[f];
  }

  void rebuildTessellationCache (int tessellation) {
    this.cachedSubFacesByFace = new float[skyFaces.length][][][];

    for (int f = 0; f < skyFaces.length; f++) {
      this.cachedSubFacesByFace[f] = computeTessellatedSubFaces(f, tessellation);
    }

    this.cachedTessellationLevel = tessellation;
  }

  float[][][] computeTessellatedSubFaces (int f, int tessellation) {
    int totalNumberOfSubs = 1;
    if (tessellation > 0) {
      totalNumberOfSubs = skyFaces[f].length * int(funcs.roundTo(pow(4, tessellation - 1), 1));
    }

    float[][] base_Vertices = new float[skyFaces[f].length][3];
    for (int j = 0; j < skyFaces[f].length; j++) {
      int vNo = skyFaces[f][j];
      base_Vertices[j][0] = skyVertices[vNo][0];
      base_Vertices[j][1] = skyVertices[vNo][1];
      base_Vertices[j][2] = skyVertices[vNo][2];
    }

    float[][][] subFaces = new float[totalNumberOfSubs][][];
    for (int n = 0; n < totalNumberOfSubs; n++) {
      float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);
      for (int j = 0; j < subFace.length; j++) {
        subFace[j] = funcs.vec3_unit(subFace[j]);
      }
      subFaces[n] = subFace;
    }

    return subFaces;
  }


  public void to_XML (XML xml) {    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "displaySurface", this.displaySurface);
    XML_setBoolean(parent, "displayStarsTexture", this.displayStarsTexture);
    XML_setInt(parent, "displayTessellation", this.displayTessellation);
    XML_setFloat(parent, "radius", this.radius);
    XML_setInt(parent, "activeColorScaleIndex", this.activeColorScaleIndex);
    XML_setInt(parent, "activeColorScaleDirection", this.activeColorScaleDirection);
    XML_setFloat(parent, "activeColorScaleFactor", this.activeColorScaleFactor);
    XML_setInt(parent, "passiveColorScaleIndex", this.passiveColorScaleIndex);
    XML_setInt(parent, "passiveColorScaleDirection", this.passiveColorScaleDirection);
    XML_setFloat(parent, "passiveColorScaleFactor", this.passiveColorScaleFactor);
    XML_setFloat(parent, "inclinationStep", this.inclinationStep);
    XML_setFloat(parent, "orientationStep", this.orientationStep);
    XML_setInt(parent, "inclinationCount", this.inclinationCount);
    XML_setInt(parent, "orientationCount", this.orientationCount);
    XML_setFloat(parent, "calculatedResolution", this.calculatedResolution);
  }

  public void from_XML (XML xml) {    XML parent = xml.getChild(this.CLASS_STAMP);
    this.displaySurface = XML_getBoolean(parent, "displaySurface");
    this.displayStarsTexture = XML_getBoolean(parent, "displayStarsTexture");
    this.displayTessellation = XML_getInt(parent, "displayTessellation");
    this.radius = XML_getFloat(parent, "radius");
    this.activeColorScaleIndex = XML_getInt(parent, "activeColorScaleIndex");
    this.activeColorScaleDirection = XML_getInt(parent, "activeColorScaleDirection");
    this.activeColorScaleFactor = XML_getFloat(parent, "activeColorScaleFactor");
    this.passiveColorScaleIndex = XML_getInt(parent, "passiveColorScaleIndex");
    this.passiveColorScaleDirection = XML_getInt(parent, "passiveColorScaleDirection");
    this.passiveColorScaleFactor = XML_getFloat(parent, "passiveColorScaleFactor");
    this.inclinationStep = XML_getFloat(parent, "inclinationStep");
    this.orientationStep = XML_getFloat(parent, "orientationStep");
    this.inclinationCount = XML_getInt(parent, "inclinationCount");
    this.orientationCount = XML_getInt(parent, "orientationCount");
    this.calculatedResolution = XML_getFloat(parent, "calculatedResolution");
  }
}

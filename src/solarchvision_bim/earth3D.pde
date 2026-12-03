class Earth3D {

  final static String CLASS_STAMP = "earth3D";

  final static float LONGITUDE_SPAN = 360.0;
  final static float LATITUDE_SPAN  = 180.0;
  final static float BOUNDARY_SCALE = 0.001; // filenames encode boundaries in millidegrees

  // Trades off area shown vs. mesh detail per area, at roughly constant
  // total mesh complexity: scales the clip radius (how much of the globe
  // is rendered around the station) and lat_step/lon_step (the mesh's own
  // tessellation resolution) together, since clipRadiusDegrees_X /
  // lat_step (or lon_step) - i.e. vertex count - stays fixed either way.
  // Exposed as a spinner (see uiRollout.pde); whenever it changes,
  // recomputeLevelOfDetailDependents() must be called to keep
  // clipRadiusDegrees_Lat/Lon and lat_step/lon_step in sync, since those
  // are plain stored fields, not computed on the fly.
  float levelOfDetail = 4.0; // 0.25, 0.5, 1, 2, 4,

  Earth3D () { // constructor
    recomputeLevelOfDetailDependents();
  }

  float clipRadiusDegrees_Lat = -1;
  float clipRadiusDegrees_Lon = -1;

  float lat_step = -1;
  float lon_step = -1;

  void recomputeLevelOfDetailDependents () {
    this.clipRadiusDegrees_Lat = 4.0 / this.levelOfDetail;
    this.clipRadiusDegrees_Lon = 4.0 / this.levelOfDetail;
    this.lat_step = this.clipRadiusDegrees_Lat / 32.0;
    this.lon_step = this.clipRadiusDegrees_Lon / 32.0;

    // now recompute this:
    this.clipRadiusDegrees_Lon = computeClipRadiusDegreesLon(((float) STATION.getLatitude()));
  }

  // Spacing (in degrees) of the displayed lat/lon grid lines - independent
  // of lat_step/lon_step, which are the mesh's own tessellation
  // resolution. This lets lat_step/lon_step be lowered (e.g. to 0.5 or
  // 0.25) for a smoother/more detailed sphere without also crowding the
  // grid with a line at every tiny mesh row - only edges that land on a
  // multiple of gridStepDegrees are drawn (see isRoundGridLine() below).
  float gridStepDegrees = 1;

  boolean displaySurface = true;
  boolean displayTexture = true;

  boolean showTexture () {
    return this.displayTexture &&
      (WIN3D.shadingMode != SHADE.Global_Solar) &&
      (WIN3D.shadingMode != SHADE.Vertex_Elevation);
  }

  int fillStationGridCell = -2; // -2: fill station cell with quads subdivided midway to the station (center quad leveled to z=0), -1: fill station cell with triangles pointing to the station, 0: skip fill, 1: normal fill

  PImage[] Map;
  float[][] BoundariesX;
  float[][] BoundariesY;

  String Path;

  String[] Filenames = new String[] {
    "Z_180000_-090000_-180000_090000_EN_FR_.jpg"
  };

  float stationElevationBump = 0;

  class FaceVertex {
    float x, y, z;
    float u, v;
    float w; // the raw bump from computeElevationBump(), isolated from z's curvature term - see buildSubFace() and addFaceWIN3D()'s Vertex_Elevation handling
  }

  void resize_images () {
    int n = this.Filenames.length;
    this.Map = new PImage [n];
    this.BoundariesX = new float [n][2];
    this.BoundariesY = new float [n][2];
  }

  void load_images () {
    for (int i = 0; i < this.Filenames.length; i++) {
      loadOneImage(i);
    }
  }

  void loadOneImage (int i) {
    String MapFilename = this.Path + "/" + this.Filenames[i];
    String[] Parts = split(this.Filenames[i], '_');

    this.BoundariesX[i][0] = -float(Parts[1]) * BOUNDARY_SCALE;
    this.BoundariesY[i][0] =  float(Parts[2]) * BOUNDARY_SCALE;
    this.BoundariesX[i][1] = -float(Parts[3]) * BOUNDARY_SCALE;
    this.BoundariesY[i][1] =  float(Parts[4]) * BOUNDARY_SCALE;

    //println("\nLoading:", MapFilename);
    this.Map[i] = loadImage(MapFilename);
  }

  boolean shouldDraw (int target_window) {
    if (!this.displaySurface) return false;
    if (target_window == TypeWindow.STUDY) return false;
    if (target_window == TypeWindow.WORLD) return false;
    return true;
  }

  float clamp01 (float value) {
    if (value > 1) return 1;
    if (value < 0) return 0;
    return value;
  }

  // elevation estimate (meters)
  float computeElevationBump (float Alpha, float Beta) {
    int i = 0; // pick the first image - there is only one.
    PImage textureImage = this.Map[i];

    // Beta can arrive unwrapped relative to the station (see unwrapLon()
    // in draw()), i.e. outside the image's actual -180..180 range for
    // stations near the antimeridian. Wrap it back in first, or those
    // cells would all get clamped to one edge column instead of sampling
    // the geographically correct side.
    float wrappedBeta = Beta;
    while (wrappedBeta > this.BoundariesX[i][1]) wrappedBeta -= 360;
    while (wrappedBeta < this.BoundariesX[i][0]) wrappedBeta += 360;

    float u = (wrappedBeta - this.BoundariesX[i][0]) / (this.BoundariesX[i][1] - this.BoundariesX[i][0]);
    float v = (this.BoundariesY[i][1] - Alpha) / (this.BoundariesY[i][1] - this.BoundariesY[i][0]);

    int px = constrain(int(u * textureImage.width), 0, textureImage.width - 1);
    int py = constrain(int(v * textureImage.height), 0, textureImage.height - 1);

    color c = textureImage.get(px, py);

    // Processing's own green(c) delegates to the active PGraphics' current
    // color mode (this.g) - unavailable (null) before a real sketch
    // surface exists (setup()/size() having actually run), which this
    // function otherwise has no need for at all. This app never calls
    // colorMode() anywhere, so it's always Processing's default RGB with
    // an 0-255 range - under that default, green(c) is exactly this bit
    // extraction, with no scaling to account for; the whole point of
    // spelling it out directly is sidestepping the this.g dependency, not
    // a difference in what it computes.
    float brightness = (c >> 8) & 0xFF;

    float z = 6400.0 * // as applied by NASA map: https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/topography-bathymetry-maps/
      brightness / 255.0;
    return z;
  }

  // Bilinearly interpolates the elevation bump at (lat, lon) from the 4
  // surrounding grid corners (aligned to lat_step/lon_step, the same grid
  // the render loop steps through), rather than a single point sample.
  // The station's own (lat, lon) generally doesn't land exactly on a grid
  // vertex, so a single sample effectively snaps to whichever pixel a
  // particular rounding happens to pick; interpolating instead gives a
  // baseline consistent with how the surrounding terrain's own vertices
  // are computed.
  float computeElevationBumpBilinear (float lat, float lon) {
    float alphaTop    = 90 - floor((90 - lat) / this.lat_step) * this.lat_step;
    float alphaBottom = alphaTop - this.lat_step;

    float betaRight = 180 - floor((180 - lon) / this.lon_step) * this.lon_step;
    float betaLeft  = betaRight - this.lon_step;

    float bumpTopLeft     = computeElevationBump(alphaTop,    betaLeft);
    float bumpTopRight    = computeElevationBump(alphaTop,    betaRight);
    float bumpBottomLeft  = computeElevationBump(alphaBottom, betaLeft);
    float bumpBottomRight = computeElevationBump(alphaBottom, betaRight);

    float tLat = (lat - alphaBottom) / (alphaTop - alphaBottom);
    float tLon = (lon - betaLeft) / (betaRight - betaLeft);

    float bumpBottom = lerp(bumpBottomLeft, bumpBottomRight, tLon);
    float bumpTop     = lerp(bumpTopLeft, bumpTopRight, tLon);

    return lerp(bumpBottom, bumpTop, tLat);
  }

  // True when (Alpha, unwrappedBeta) - a subFace's top-latitude/right-
  // longitude corner, as passed around the draw() loop - is the same grid
  // cell that the station's own (lat, lon) falls inside (i.e. the same
  // alphaTop/betaRight cell computeElevationBumpBilinear() interpolates
  // between). Used by draw() to implement fillStationGridCell.
  boolean isStationGridCell (float Alpha, float unwrappedBeta, float stationLat, float stationLon) {
    float alphaTop  = 90  - floor((90  - stationLat) / this.lat_step) * this.lat_step;
    float betaRight = 180 - floor((180 - stationLon) / this.lon_step) * this.lon_step;

    return (abs(Alpha - alphaTop) < 0.0001) && (abs(unwrappedBeta - betaRight) < 0.0001);
  }

  // True when value is (within floating-point tolerance) a multiple of
  // gridStepDegrees - used to decide whether a mesh edge coincides with a
  // displayed grid line, independent of the mesh's own (possibly much
  // finer) tessellation step.
  boolean isRoundGridLine (float value, float step) {
    if (step <= 0) return false;
    float nearest = round(value / step) * step;
    return abs(value - nearest) < 0.0001;
  }

  // Shifts lon by a multiple of 360 so it falls within 180 degrees of
  // referenceLon. Tile boundaries and the render loop's own Beta both
  // range over a fixed (-180, 180] domain, so without this, a station
  // within clipRadiusDegrees_Lon of the antimeridian would silently miss every
  // tile (and every drawn cell) on the far side of the seam - not a "no
  // tile" case (so the null-texture fallback wouldn't even catch it), but
  // a wrong/incomplete result. Longitude is periodic, so shifting values
  // into a consistent local frame near referenceLon doesn't change what
  // they represent.
  float unwrapLon (float lon, float referenceLon) {
    float unwrapped = lon;
    while (unwrapped - referenceLon > 180) unwrapped -= 360;
    while (unwrapped - referenceLon < -180) unwrapped += 360;
    return unwrapped;
  }

  float computeClipRadiusDegreesLon (float stationLat) {
    float lon = round(this.clipRadiusDegrees_Lat / funcs.cos_ang(stationLat));
    lon = min(lon, 180); // beyond 180 the window already covers every longitude - and cos_ang(90) = 0 would otherwise blow this up as stationLat approaches a pole
    return max(lon, 1);
  }

  // Earth3D depends only on WORLD's local "E" tile system
  // (input/images/worldmap), never on any whole-globe image of its own -
  // draw() only renders a small patch of the globe around the station (see
  // clipRadiusDegrees_Lat/clipRadiusDegrees_Lon below), so there's no need for whole-globe coverage,
  // and the "E" tiles are far more detailed per degree. Locations no "E"
  // tile covers simply aren't drawn (see draw()'s early return below)
  // rather than falling back to a lower-resolution image.
  //
  // The clip window can straddle more than one "E" tile (the station can
  // sit near a tile edge), so this doesn't just look up a single tile: it
  // uses one directly when it fully contains the clip window (best
  // quality, no resampling), or composites every overlapping tile into one
  // mosaic image otherwise - mirroring the overlap/crop math viewportMap.pde's
  // own drawZoomedTiles() uses to composite neighboring tiles on screen.
  //
  // Cached and only rebuilt when the station's location actually changes,
  // since compositing a mosaic is comparatively expensive and draw() can
  // run every frame while navigating.
  PImage cachedTextureImage = null;
  float cachedTextureBx1, cachedTextureBx2, cachedTextureBy1, cachedTextureBy2;
  String cachedTextureLabel = "";
  String cachedTexturePath = ""; // "" means synthetic/composited - no single file to copy for export
  String cachedTextureFilename = "";
  float cachedStationLon = Float.NaN;
  float cachedStationLat = Float.NaN;
  float cachedLevelOfDetail = Float.NaN;

  void resolveTextureSource () {
    float stationLon = ((float) STATION.getLongitude());
    float stationLat = ((float) STATION.getLatitude());

    if ((abs(stationLon - this.cachedStationLon) < 0.0001) &&
        (abs(stationLat - this.cachedStationLat) < 0.0001) &&
        (abs(this.levelOfDetail - this.cachedLevelOfDetail) < 0.0001)) {
      return; // still valid - station hasn't moved and levelOfDetail hasn't changed (whether or not a texture was found last time)
    }

    this.clipRadiusDegrees_Lon = computeClipRadiusDegreesLon(stationLat);

    IntList overlapping = new IntList();
    for (int i = 0; i < WORLD.numMaps; i++) {
      if (!WORLD.VIEW_Filenames[i].substring(0, 1).equals("E")) continue;

      float tLon1 = unwrapLon(WORLD.VIEW_BoundariesX[i][0], stationLon);
      float tLon2 = unwrapLon(WORLD.VIEW_BoundariesX[i][1], stationLon);
      float tLat1 = WORLD.VIEW_BoundariesY[i][0];
      float tLat2 = WORLD.VIEW_BoundariesY[i][1];

      boolean overlaps = (tLon2 > stationLon - this.clipRadiusDegrees_Lon) && (tLon1 < stationLon + this.clipRadiusDegrees_Lon) &&
                          (tLat2 > stationLat - this.clipRadiusDegrees_Lat) && (tLat1 < stationLat + this.clipRadiusDegrees_Lat);
      if (overlaps) overlapping.append(i);
    }

    if (overlapping.size() == 0) {
      this.cachedTextureImage = null; // no local tile covers this location - nothing to draw
    } else if ((overlapping.size() == 1) && worldTileFullyCoversWindow(overlapping.get(0), stationLon, stationLat)) {
      useWorldTileDirectly(overlapping.get(0), stationLon);
    } else {
      compositeWorldTiles(overlapping, stationLon, stationLat);
    }

    this.cachedStationLon = stationLon;
    this.cachedStationLat = stationLat;
    this.cachedLevelOfDetail = this.levelOfDetail;
  }

  boolean worldTileFullyCoversWindow (int tileIndex, float stationLon, float stationLat) {
    float tLon1 = unwrapLon(WORLD.VIEW_BoundariesX[tileIndex][0], stationLon);
    float tLon2 = unwrapLon(WORLD.VIEW_BoundariesX[tileIndex][1], stationLon);

    return (tLon1 <= stationLon - this.clipRadiusDegrees_Lon) &&
           (tLon2 >= stationLon + this.clipRadiusDegrees_Lon) &&
           (WORLD.VIEW_BoundariesY[tileIndex][0] <= stationLat - this.clipRadiusDegrees_Lat) &&
           (WORLD.VIEW_BoundariesY[tileIndex][1] >= stationLat + this.clipRadiusDegrees_Lat);
  }

  void useWorldTileDirectly (int tileIndex, float stationLon) {
    this.cachedTextureImage    = WORLD.getTileImage(tileIndex);
    this.cachedTextureBx1      = unwrapLon(WORLD.VIEW_BoundariesX[tileIndex][0], stationLon);
    this.cachedTextureBx2      = unwrapLon(WORLD.VIEW_BoundariesX[tileIndex][1], stationLon);
    this.cachedTextureBy1      = WORLD.VIEW_BoundariesY[tileIndex][0];
    this.cachedTextureBy2      = WORLD.VIEW_BoundariesY[tileIndex][1];
    this.cachedTexturePath     = WORLD.ViewFolder + "/" + WORLD.VIEW_Filenames[tileIndex];
    this.cachedTextureFilename = WORLD.VIEW_Filenames[tileIndex];
    this.cachedTextureLabel    = "EarthSphereE" + nf(tileIndex, 0);
  }

  // Composites every tile in `overlapping` into one square mosaic image
  // covering the clip window (clamped to the tiles' own combined extent,
  // same as WORLD.drawZoomedTiles() does, so the mosaic doesn't reserve
  // space for area with no image data at all). Points that still fall
  // outside that combined extent simply sample the mosaic's clamped edge
  // pixel (see clamp01() in buildSubFace()'s callers) rather than showing
  // a hard-edged gap.
  void compositeWorldTiles (IntList overlapping, float stationLon, float stationLat) {

    float winLon1 = stationLon - this.clipRadiusDegrees_Lon;
    float winLon2 = stationLon + this.clipRadiusDegrees_Lon;
    float winLat1 = stationLat - this.clipRadiusDegrees_Lat;
    float winLat2 = stationLat + this.clipRadiusDegrees_Lat;

    float combinedLon1 = FLOAT_undefined;
    float combinedLon2 = -FLOAT_undefined;
    float combinedLat1 = FLOAT_undefined;
    float combinedLat2 = -FLOAT_undefined;

    for (int k = 0; k < overlapping.size(); k++) {
      int i = overlapping.get(k);
      combinedLon1 = min(combinedLon1, unwrapLon(WORLD.VIEW_BoundariesX[i][0], stationLon));
      combinedLon2 = max(combinedLon2, unwrapLon(WORLD.VIEW_BoundariesX[i][1], stationLon));
      combinedLat1 = min(combinedLat1, WORLD.VIEW_BoundariesY[i][0]);
      combinedLat2 = max(combinedLat2, WORLD.VIEW_BoundariesY[i][1]);
    }

    winLon1 = max(winLon1, combinedLon1);
    winLon2 = min(winLon2, combinedLon2);
    winLat1 = max(winLat1, combinedLat1);
    winLat2 = min(winLat2, combinedLat2);

    int outputSize = 1024;
    PGraphics buffer = createGraphics(outputSize, outputSize);
    buffer.beginDraw();
    buffer.background(0);

    for (int k = 0; k < overlapping.size(); k++) {
      int i = overlapping.get(k);

      PImage tileImage = WORLD.getTileImage(i);

      float tileLon1 = unwrapLon(WORLD.VIEW_BoundariesX[i][0], stationLon);
      float tileLon2 = unwrapLon(WORLD.VIEW_BoundariesX[i][1], stationLon);
      float tileLat1 = WORLD.VIEW_BoundariesY[i][0];
      float tileLat2 = WORLD.VIEW_BoundariesY[i][1];

      float overlapLon1 = max(tileLon1, winLon1);
      float overlapLon2 = min(tileLon2, winLon2);
      float overlapLat1 = max(tileLat1, winLat1);
      float overlapLat2 = min(tileLat2, winLat2);

      if ((overlapLon1 >= overlapLon2) || (overlapLat1 >= overlapLat2)) continue; // no overlap with this tile

      int u1 = int(tileImage.width  * (overlapLon1 - tileLon1) / (tileLon2 - tileLon1));
      int u2 = min(tileImage.width,  int(ceil(tileImage.width  * (overlapLon2 - tileLon1) / (tileLon2 - tileLon1))));
      int v1 = int(tileImage.height * (tileLat2 - overlapLat2) / (tileLat2 - tileLat1));
      int v2 = min(tileImage.height, int(ceil(tileImage.height * (tileLat2 - overlapLat1) / (tileLat2 - tileLat1))));

      float destX1 = outputSize * (overlapLon1 - winLon1) / (winLon2 - winLon1);
      float destX2 = outputSize * (overlapLon2 - winLon1) / (winLon2 - winLon1);
      float destY1 = outputSize * (winLat2 - overlapLat2) / (winLat2 - winLat1);
      float destY2 = outputSize * (winLat2 - overlapLat1) / (winLat2 - winLat1);

      buffer.image(tileImage, destX1, destY1, destX2 - destX1, destY2 - destY1, u1, v1, u2, v2);
    }

    buffer.endDraw();

    this.cachedTextureImage    = buffer.get();
    this.cachedTextureBx1      = winLon1;
    this.cachedTextureBx2      = winLon2;
    this.cachedTextureBy1      = winLat1;
    this.cachedTextureBy2      = winLat2;
    this.cachedTexturePath     = ""; // synthetic - writeTextureMap() saves cachedTextureImage directly
    this.cachedTextureFilename = "EarthSphereE_mosaic.jpg";
    this.cachedTextureLabel    = "EarthSphereEmosaic";
  }

  // --- WIN3D retained-mode cache -------------------------------------------
  // This sphere is location-driven, not model-driven: nothing it renders
  // depends on allFaces/allModel1Ds/etc, so unlike faces.pde/model1Ds.pde
  // this cache is deliberately NOT tied to endScene3DChange() - orbiting the
  // camera or editing the 3D model should never rebuild it, only the
  // station moving (or the handful of other things below) should. Every
  // one of those inputs is a cheap scalar (or, for the resolved texture
  // tile, one PImage reference plus its 4 boundary floats), so rather than
  // chase every UI control that could touch one of them (same lesson as
  // faces.pde's shading knobs), win3DCache_isValid() just compares the
  // live values against what the cache was built with on every draw() -
  // no separate "something changed" hook needed at all.
  PShape win3DCache = null;

  float win3DCache_stationLat = Float.NaN;
  float win3DCache_stationLon = Float.NaN;
  float win3DCache_clipRadiusDegrees_Lat = Float.NaN;
  float win3DCache_clipRadiusDegrees_Lon = Float.NaN;
  float win3DCache_lat_step = Float.NaN;
  float win3DCache_lon_step = Float.NaN;
  float win3DCache_gridStepDegrees = Float.NaN;
  int win3DCache_fillStationGridCell = Integer.MIN_VALUE;
  boolean win3DCache_displayTexture = true;
  int win3DCache_shadingMode = -1;
  int win3DCache_impactTypeIndex = -1;
  int win3DCache_activeColorScaleIndex = -1;
  int win3DCache_activeColorScaleDirection = 0;
  float win3DCache_activeColorScaleFactor = -1;
  int win3DCache_passiveColorScaleIndex = -1;
  int win3DCache_passiveColorScaleDirection = 0;
  float win3DCache_passiveColorScaleFactor = -1;
  int win3DCache_terrainColorScaleIndex = -1;
  int win3DCache_terrainColorScaleDirection = 0;
  float win3DCache_terrainColorScaleFactor = -1;
  PImage win3DCache_textureImage = null;
  float win3DCache_textureBx1 = Float.NaN;
  float win3DCache_textureBx2 = Float.NaN;
  float win3DCache_textureBy1 = Float.NaN;
  float win3DCache_textureBy2 = Float.NaN;
  int win3DCache_impactDisplayDay = Integer.MIN_VALUE;

  // Grid-line edges are deliberately NOT baked into win3DCache as LINES
  // child PShapes - that was tried for faces.pde's edges too and never
  // actually rendered there, in any ordering of the style calls. These are
  // cached as the same plain object-space endpoint data flushEdgeBatch()
  // already draws from every frame, and draw() replays them through that
  // same, already-proven immediate-mode call on a cache hit too - still
  // far cheaper than before, since it skips the tessellation loop that
  // built them, it just doesn't try to route them through a PShape.
  ArrayList<float[][]> win3DCache_majorGridEdgeBatch = null;
  ArrayList<float[][]> win3DCache_minorGridEdgeBatch = null;

  boolean win3DCache_isValid () {
    return this.win3DCache != null &&
      this.win3DCache_stationLat                 == ((float) STATION.getLatitude()) &&
      this.win3DCache_stationLon                 == ((float) STATION.getLongitude()) &&
      this.win3DCache_clipRadiusDegrees_Lat       == this.clipRadiusDegrees_Lat &&
      this.win3DCache_clipRadiusDegrees_Lon       == this.clipRadiusDegrees_Lon &&
      this.win3DCache_lat_step                    == this.lat_step &&
      this.win3DCache_lon_step                    == this.lon_step &&
      this.win3DCache_gridStepDegrees             == this.gridStepDegrees &&
      this.win3DCache_fillStationGridCell         == this.fillStationGridCell &&
      this.win3DCache_displayTexture              == this.displayTexture &&
      this.win3DCache_shadingMode                 == WIN3D.shadingMode &&
      this.win3DCache_impactTypeIndex             == WIN3D.impactTypeIndex &&
      this.win3DCache_activeColorScaleIndex       == allFaces.activeColorScaleIndex &&
      this.win3DCache_activeColorScaleDirection   == allFaces.activeColorScaleDirection &&
      this.win3DCache_activeColorScaleFactor      == allFaces.activeColorScaleFactor &&
      this.win3DCache_passiveColorScaleIndex      == allFaces.passiveColorScaleIndex &&
      this.win3DCache_passiveColorScaleDirection  == allFaces.passiveColorScaleDirection &&
      this.win3DCache_passiveColorScaleFactor     == allFaces.passiveColorScaleFactor &&
      this.win3DCache_terrainColorScaleIndex      == Terrain.colorScaleIndex &&
      this.win3DCache_terrainColorScaleDirection  == Terrain.colorScaleDirection &&
      this.win3DCache_terrainColorScaleFactor     == Terrain.colorScaleFactor &&
      this.win3DCache_textureImage                == this.cachedTextureImage &&
      this.win3DCache_textureBx1                  == this.cachedTextureBx1 &&
      this.win3DCache_textureBx2                  == this.cachedTextureBx2 &&
      this.win3DCache_textureBy1                  == this.cachedTextureBy1 &&
      this.win3DCache_textureBy2                  == this.cachedTextureBy2 &&
      this.win3DCache_impactDisplayDay            == impactDisplayDay;
  }

  void win3DCache_recordState () {
    this.win3DCache_stationLat                = ((float) STATION.getLatitude());
    this.win3DCache_stationLon                = ((float) STATION.getLongitude());
    this.win3DCache_clipRadiusDegrees_Lat      = this.clipRadiusDegrees_Lat;
    this.win3DCache_clipRadiusDegrees_Lon      = this.clipRadiusDegrees_Lon;
    this.win3DCache_lat_step                   = this.lat_step;
    this.win3DCache_lon_step                   = this.lon_step;
    this.win3DCache_gridStepDegrees            = this.gridStepDegrees;
    this.win3DCache_fillStationGridCell        = this.fillStationGridCell;
    this.win3DCache_displayTexture             = this.displayTexture;
    this.win3DCache_shadingMode                = WIN3D.shadingMode;
    this.win3DCache_impactTypeIndex            = WIN3D.impactTypeIndex;
    this.win3DCache_activeColorScaleIndex      = allFaces.activeColorScaleIndex;
    this.win3DCache_activeColorScaleDirection  = allFaces.activeColorScaleDirection;
    this.win3DCache_activeColorScaleFactor     = allFaces.activeColorScaleFactor;
    this.win3DCache_passiveColorScaleIndex     = allFaces.passiveColorScaleIndex;
    this.win3DCache_passiveColorScaleDirection = allFaces.passiveColorScaleDirection;
    this.win3DCache_passiveColorScaleFactor    = allFaces.passiveColorScaleFactor;
    this.win3DCache_terrainColorScaleIndex     = Terrain.colorScaleIndex;
    this.win3DCache_terrainColorScaleDirection = Terrain.colorScaleDirection;
    this.win3DCache_terrainColorScaleFactor    = Terrain.colorScaleFactor;
    this.win3DCache_textureImage               = this.cachedTextureImage;
    this.win3DCache_textureBx1                 = this.cachedTextureBx1;
    this.win3DCache_textureBx2                 = this.cachedTextureBx2;
    this.win3DCache_textureBy1                 = this.cachedTextureBy1;
    this.win3DCache_textureBy2                 = this.cachedTextureBy2;
    this.win3DCache_impactDisplayDay           = impactDisplayDay;
  }

  // Cache-building counterparts of beginWIN3DSphere()/addFaceWIN3D()/
  // addTriangleWIN3D()/endWIN3DSphere() - same math, same per-vertex
  // shading calls, but recorded into a PShape child instead of issued to
  // WIN3D.graphics. Called alongside (not instead of) the live WIN3D.
  // graphics.* calls in draw()'s loop, using the same already-computed
  // subFace/stationVertex/etc. values, so the generation logic itself is
  // never duplicated - only the "where do these vertices go" target is.
  void cacheBeginSphere (PShape sphereChild, PImage textureImage) {
    sphereChild.beginShape(QUADS);
    sphereChild.noStroke();
    if (this.showTexture()) {
      sphereChild.texture(textureImage);
    }
  }

  void cacheAddFaceWIN3D (PShape sphereChild, FaceVertex[] subFace, PImage textureImage, int PAL_type, int PAL_direction, float PAL_multiplier) {
    if (!this.showTexture()) {
      for (int s = 0; s < subFace.length; s++) {
        int s_prev = (s + subFace.length - 1) % subFace.length;
        int s_next = (s + 1) % subFace.length;

        float[] VERTEX_now  = { subFace[s].x,      subFace[s].y,      subFace[s].z };
        float[] VERTEX_prev = { subFace[s_prev].x,  subFace[s_prev].y,  subFace[s_prev].z };
        float[] VERTEX_next = { subFace[s_next].x,  subFace[s_next].y,  subFace[s_next].z };

        float[] COL = { 255, 255, 255, 255 };
        if (WIN3D.shadingMode == SHADE.Global_Solar) {
          COL = SHADE.vertexRender_Global_Solar(VERTEX_now, VERTEX_prev, VERTEX_next, PAL_type, PAL_direction, PAL_multiplier);
        }
        if (WIN3D.shadingMode == SHADE.Vertex_Elevation) {
          float[] VERTEX_elevation = { subFace[s].x, subFace[s].y, subFace[s].w };
          COL = SHADE.vertexRender_Vertex_Elevation(VERTEX_elevation, PAL_type, PAL_direction, PAL_multiplier);
        }

        sphereChild.fill(COL[1], COL[2], COL[3], COL[0]);
        sphereChild.vertex(
          subFace[s].x * overallScale * WIN3D.scale,
          -subFace[s].y * overallScale * WIN3D.scale,
          subFace[s].z * overallScale * WIN3D.scale
        );
      }
      return;
    }

    for (int s = 0; s < subFace.length; s++) {
      float u = clamp01(subFace[s].u);
      float v = clamp01(subFace[s].v);
      sphereChild.vertex(
        subFace[s].x * overallScale * WIN3D.scale,
        -subFace[s].y * overallScale * WIN3D.scale,
        subFace[s].z * overallScale * WIN3D.scale,
        u * textureImage.width,
        v * textureImage.height
      );
    }
  }

  void cacheAddTriangleWIN3D (PShape sphereChild, FaceVertex a, FaceVertex b, FaceVertex c, PImage textureImage, int PAL_type, int PAL_direction, float PAL_multiplier) {
    FaceVertex[] triangleAsQuad = { a, b, c, c };
    cacheAddFaceWIN3D(sphereChild, triangleAsQuad, textureImage, PAL_type, PAL_direction, PAL_multiplier);
  }

  void cacheEndSphere (PShape group, PShape sphereChild) {
    sphereChild.endShape();
    group.addChild(sphereChild);
  }

  void draw (int target_window) {
    if (!shouldDraw(target_window)) return;

    resolveTextureSource();

    // Shaded WIN3D rendering (displayTexture false) doesn't need a
    // worldmap texture tile at all - it colors vertices from the
    // elevation image (this.Map[0], loaded separately, global coverage)
    // and the vertex's own position, not from cachedTextureImage. Only
    // bail out here when a texture is actually required: textured WIN3D
    // rendering, or HTML/OBJ export (which doesn't support shaded
    // rendering in this implementation).
    boolean needsTexture = this.showTexture() || (target_window != TypeWindow.WIN3D);
    if (needsTexture && (this.cachedTextureImage == null)) return; // no local "E" tile covers this location

    PImage textureImage    = this.cachedTextureImage;
    float bx1              = 0;
    float bx2              = 0;
    float by1              = 0;
    float by2              = 0;
    String texturePath     = "";
    String textureFilename = "";
    String textureLabel    = "";

    if (this.cachedTextureImage != null) {
      bx1              = this.cachedTextureBx1;
      bx2              = this.cachedTextureBx2;
      by1              = this.cachedTextureBy1;
      by2              = this.cachedTextureBy2;
      texturePath      = this.cachedTexturePath;
      textureFilename  = this.cachedTextureFilename;
      textureLabel     = this.cachedTextureLabel;
    }

    float ScaleX  = (bx2 - bx1) / LONGITUDE_SPAN;
    float ScaleY  = (by2 - by1) / LATITUDE_SPAN;
    float CEN_lon = 0.5 * (bx1 + bx2);
    float CEN_lat = 0.5 * (by1 + by2);

    if (this.showTexture() && (target_window == TypeWindow.HTML || target_window == TypeWindow.OBJ3D)) {
      writeMaterial(target_window, textureLabel, texturePath, textureFilename);
    }

    num_vertices_added = 0;

    int end_turn = (target_window == TypeWindow.OBJ3D) ? 3 : 1;

    // At the default resolution this grid is 180x360 = 64,800 quads. The
    // WIN3D path used to open a separate beginShape()/texture()/endShape()
    // for every single one of them - i.e. up to 64,800 texture-bind calls
    // per frame. Batch them into one shape instead: the whole sphere uses a
    // single texture image for the whole draw() call, so there's no need
    // to rebind it per quad.
    boolean isWin3D = (target_window == TypeWindow.WIN3D);

    // Camera-only WIN3D frames (orbit/pan/zoom/roll) with a valid cache
    // skip the entire tessellation loop below (and the texture/elevation
    // setup above it was worth keeping, since resolveTextureSource()
    // already memoizes itself) - just replay the cached PShape and stop.
    if (isWin3D && this.win3DCache_isValid()) {
      WIN3D.graphics.shape(this.win3DCache);
      flushEdgeBatch(this.win3DCache_majorGridEdgeBatch, color(0), 2);
      flushEdgeBatch(this.win3DCache_minorGridEdgeBatch, color(255), 1);
      return;
    }

    // Rebuilding (or never cached yet): the cache is built alongside the
    // existing live rendering below, using the same already-computed
    // subFace/stationVertex/etc. values, so this frame's on-screen output
    // still comes from the unchanged WIN3D.graphics.* calls - the cache
    // only affects future frames.
    PShape win3DCacheGroup = isWin3D ? createShape(GROUP) : null;
    PShape win3DCacheSphereChild = isWin3D ? createShape() : null;

    if (isWin3D) {
      beginWIN3DSphere(textureImage);
      cacheBeginSphere(win3DCacheSphereChild, textureImage);
    }

    ArrayList<float[][]> majorGridEdgeBatch = isWin3D ? new ArrayList<float[][]>() : null;
    ArrayList<float[][]> minorGridEdgeBatch = isWin3D ? new ArrayList<float[][]>() : null;

    float stationLon = ((float) STATION.getLongitude());
    float stationLat = ((float) STATION.getLatitude());

    // Used as the "ground plane" baseline in buildSubFace(), instead of
    // STATION.getElevation() - the elevation image's own estimate at other
    // points is what shapes the surrounding terrain, so the baseline needs
    // to come from that same source evaluated at the station's own
    // coordinate. Mixing in STATION.getElevation() (an independent,
    // differently-calibrated value) instead would offset the station's own
    // ground by however much the two disagree - and since every nearby
    // point is shifted by that same constant, the whole visible patch
    // (including any nearby sea) would appear uniformly displaced relative
    // to where the station actually sits.
    // Blends a single point sample with the bilinear estimate: when the
    // single sample is already the larger of the two, use it directly;
    // otherwise blend them 2:1 in favor of single-sample. Tested against
    // 16 real-world station elevations spanning flat, coastal, and
    // mountainous terrain: this 2:1 blend improved both mean error (34.1m
    // -> 30.3m) and median error (21.3m -> 14.4m) over a plain 50/50
    // blend, at a small cost to worst-case error (122.8m -> 128.0m, from
    // one station). A 50/50 blend already beat bilinear alone (over-smooths
    // steep terrain - e.g. La Paz, Quito) and single-sample alone (fully
    // discontinuous as the station moves across a grid cell boundary);
    // weighting single-sample more heavily in the blend branch leans
    // further into its better tracking of sharp local relief while still
    // getting bilinear's smoothing to damp single-sample's discontinuity.
    float singleSampleBump = computeElevationBump(stationLat, stationLon);
    float bilinearBump = computeElevationBumpBilinear(stationLat, stationLon);
    this.stationElevationBump = (singleSampleBump > bilinearBump) ? singleSampleBump : (singleSampleBump * 2 + bilinearBump) / 3.0;

    int PAL_type = SHADE.get_PAL_type();
    int PAL_direction = SHADE.get_PAL_direction();
    float PAL_multiplier = SHADE.get_PAL_multiplier();

    // Only needed when actually filling the station's grid cell (either
    // the -1 triangle fan or the -2 quad subdivision), but it's a single
    // vertex (not per-cell), so build it once up front rather than
    // re-deriving it on every matching iteration below.
    FaceVertex stationVertex = (isWin3D && (this.fillStationGridCell == -1 || this.fillStationGridCell == -2))
      ? buildStationVertex(CEN_lon, CEN_lat, ScaleX, ScaleY)
      : null;

    for (int _turn = 1; _turn <= end_turn; _turn++) {
      int f = 0;
      for (float Alpha = 90; Alpha > -90; Alpha -= this.lat_step) {
        if(Alpha > stationLat + this.clipRadiusDegrees_Lat) continue;
        if(Alpha < stationLat - this.clipRadiusDegrees_Lat) continue;

        for (float Beta = 180; Beta > -180; Beta -= this.lon_step) {
          float unwrappedBeta = unwrapLon(Beta, stationLon);
          if (unwrappedBeta > stationLon + this.clipRadiusDegrees_Lon) continue;
          if (unwrappedBeta < stationLon - this.clipRadiusDegrees_Lon) continue;

          f += 1;
          FaceVertex[] subFace = buildSubFace(Alpha, unwrappedBeta, CEN_lon, CEN_lat, ScaleX, ScaleY);

          boolean skipFill = (this.fillStationGridCell != 1) && isStationGridCell(Alpha, unwrappedBeta, stationLat, stationLon);
          boolean fillGapTriangles = skipFill && (this.fillStationGridCell == -1);
          boolean fillGapQuads = skipFill && (this.fillStationGridCell == -2);

          if (isWin3D) {
            if (!skipFill) {
              addFaceWIN3D(subFace, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddFaceWIN3D(win3DCacheSphereChild, subFace, textureImage, PAL_type, PAL_direction, PAL_multiplier);
            } else if (fillGapTriangles) {
              // Fan-fill the skipped cell with 4 triangles running from
              // each of its edges to the station itself (subFace's 4
              // corners, taken consecutively, are exactly that cell's 4
              // edges - see collectGridEdges()).
              addTriangleWIN3D(stationVertex, subFace[0], subFace[1], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addTriangleWIN3D(stationVertex, subFace[1], subFace[2], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addTriangleWIN3D(stationVertex, subFace[2], subFace[3], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addTriangleWIN3D(stationVertex, subFace[3], subFace[0], textureImage, PAL_type, PAL_direction, PAL_multiplier);

              cacheAddTriangleWIN3D(win3DCacheSphereChild, stationVertex, subFace[0], subFace[1], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddTriangleWIN3D(win3DCacheSphereChild, stationVertex, subFace[1], subFace[2], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddTriangleWIN3D(win3DCacheSphereChild, stationVertex, subFace[2], subFace[3], textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddTriangleWIN3D(win3DCacheSphereChild, stationVertex, subFace[3], subFace[0], textureImage, PAL_type, PAL_direction, PAL_multiplier);
            } else if (fillGapQuads) {
              // Subdivide the skipped cell midway to the station instead
              // of fanning all the way in: each of the cell's 4 corners
              // (A, B, C, D = subFace[0..3]) gets a midpoint toward the
              // station (a, b, c, d respectively), z-leveled to 0 (see
              // buildMidpointTowardStationWIN3D()) so the resulting center
              // quad (abcd) is always flat and ready for building
              // structures. The 4 outer quads (ABba, BCcb, CDdc, DAad)
              // pick up the fill's usual texture/shading right up to the
              // station's own cell.
              FaceVertex a = buildMidpointTowardStationWIN3D(subFace[0], stationVertex);
              FaceVertex b = buildMidpointTowardStationWIN3D(subFace[1], stationVertex);
              FaceVertex c = buildMidpointTowardStationWIN3D(subFace[2], stationVertex);
              FaceVertex d = buildMidpointTowardStationWIN3D(subFace[3], stationVertex);

              addFaceWIN3D(new FaceVertex[] { subFace[0], subFace[1], b, a }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addFaceWIN3D(new FaceVertex[] { subFace[1], subFace[2], c, b }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addFaceWIN3D(new FaceVertex[] { subFace[2], subFace[3], d, c }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addFaceWIN3D(new FaceVertex[] { subFace[3], subFace[0], a, d }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              addFaceWIN3D(new FaceVertex[] { a, b, c, d }, textureImage, PAL_type, PAL_direction, PAL_multiplier);

              cacheAddFaceWIN3D(win3DCacheSphereChild, new FaceVertex[] { subFace[0], subFace[1], b, a }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddFaceWIN3D(win3DCacheSphereChild, new FaceVertex[] { subFace[1], subFace[2], c, b }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddFaceWIN3D(win3DCacheSphereChild, new FaceVertex[] { subFace[2], subFace[3], d, c }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddFaceWIN3D(win3DCacheSphereChild, new FaceVertex[] { subFace[3], subFace[0], a, d }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
              cacheAddFaceWIN3D(win3DCacheSphereChild, new FaceVertex[] { a, b, c, d }, textureImage, PAL_type, PAL_direction, PAL_multiplier);
            }
            collectGridEdges(subFace, Alpha, unwrappedBeta, majorGridEdgeBatch, minorGridEdgeBatch);
          } else if (!skipFill) {
            drawFace(target_window, subFace, textureLabel, f, _turn);
          }
        }
      }
    }

    if (isWin3D) {
      endWIN3DSphere();
      flushEdgeBatch(majorGridEdgeBatch, color(0), 2);      // round-degree grid, black
      flushEdgeBatch(minorGridEdgeBatch, color(255), 1);    // finer mesh tessellation, white

      // The live rendering above is already correct for this frame -
      // everything from here on only prepares the cache for future frames.
      cacheEndSphere(win3DCacheGroup, win3DCacheSphereChild);

      this.win3DCache = win3DCacheGroup;
      this.win3DCache_majorGridEdgeBatch = majorGridEdgeBatch;
      this.win3DCache_minorGridEdgeBatch = minorGridEdgeBatch;
      this.win3DCache_recordState();
    }
  }

  void beginWIN3DSphere (PImage textureImage) {
    WIN3D.graphics.strokeWeight(1);
    WIN3D.graphics.noStroke();
    WIN3D.graphics.beginShape(QUADS);
    if (this.showTexture()) {
      WIN3D.graphics.texture(textureImage);
    }
  }

  // Textured mode (this.showTexture() true) samples the elevation image as
  // before. Shaded mode (false) instead colors each vertex per
  // WIN3D.shadingMode - currently SHADE.Global_Solar (sky-bucket solar
  // exposure, needs this vertex's neighbors within the same subface, same
  // as faces.pde/terrain.pde) and SHADE.Vertex_Elevation (colored by the
  // vertex's own bumped height) - falling back to plain white for any
  // other shadingMode value, matching Terrain's own default. Both modes
  // stay inside the single batched beginShape(QUADS) from
  // beginWIN3DSphere(): a texture binds once for the whole shape, and
  // per-vertex fill() works the same way within one shape too.
  void addFaceWIN3D (FaceVertex[] subFace, PImage textureImage, int PAL_type, int PAL_direction, float PAL_multiplier) {
    if (!this.showTexture()) {
      for (int s = 0; s < subFace.length; s++) {
        int s_prev = (s + subFace.length - 1) % subFace.length;
        int s_next = (s + 1) % subFace.length;

        float[] VERTEX_now  = { subFace[s].x,      subFace[s].y,      subFace[s].z };
        float[] VERTEX_prev = { subFace[s_prev].x,  subFace[s_prev].y,  subFace[s_prev].z };
        float[] VERTEX_next = { subFace[s_next].x,  subFace[s_next].y,  subFace[s_next].z };

        float[] COL = { 255, 255, 255, 255 };
        if (WIN3D.shadingMode == SHADE.Global_Solar) {
          COL = SHADE.vertexRender_Global_Solar(VERTEX_now, VERTEX_prev, VERTEX_next, PAL_type, PAL_direction, PAL_multiplier);
        }
        if (WIN3D.shadingMode == SHADE.Vertex_Elevation) {
          // display diff with station
          float[] VERTEX_elevation = { subFace[s].x, subFace[s].y, subFace[s].w };

          // display actual elevation
          // float[] VERTEX_elevation = { subFace[s].x, subFace[s].y, subFace[s].w + this.stationElevationBump};

          COL = SHADE.vertexRender_Vertex_Elevation(VERTEX_elevation, PAL_type, PAL_direction, PAL_multiplier);
        }

        WIN3D.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
        WIN3D.graphics.vertex(
          subFace[s].x * overallScale * WIN3D.scale,
          -subFace[s].y * overallScale * WIN3D.scale,
          subFace[s].z * overallScale * WIN3D.scale
        );
      }
      return;
    }

    for (int s = 0; s < subFace.length; s++) {
      float u = clamp01(subFace[s].u);
      float v = clamp01(subFace[s].v);
      WIN3D.graphics.vertex(
        subFace[s].x * overallScale * WIN3D.scale,
        -subFace[s].y * overallScale * WIN3D.scale,
        subFace[s].z * overallScale * WIN3D.scale,
        u * textureImage.width,
        v * textureImage.height
      );
    }
  }

  // Renders one triangle (a, b, c) inside the batched beginShape(QUADS)
  // from beginWIN3DSphere() by duplicating c as a 4th, degenerate vertex -
  // the a-b-c-c "quad" has a zero-length edge (c to c) and so draws as
  // the plain triangle a-b-c. Reuses addFaceWIN3D() for the actual vertex
  // emission so texturing/shading stay identical to every other face.
  // Used by draw() to fan-fill the station's own grid cell with 4
  // triangles meeting at the station (fillStationGridCell == -1) instead
  // of leaving it empty (fillStationGridCell == 0).
  void addTriangleWIN3D (FaceVertex a, FaceVertex b, FaceVertex c, PImage textureImage, int PAL_type, int PAL_direction, float PAL_multiplier) {
    FaceVertex[] triangleAsQuad = { a, b, c, c };
    addFaceWIN3D(triangleAsQuad, textureImage, PAL_type, PAL_direction, PAL_multiplier);
  }

  // Midpoint between a station grid cell's corner vertex and the station
  // vertex itself, used by draw()'s fillStationGridCell == -2 quad
  // subdivision. x/y/u/v/w are plain averages of the two
  // endpoints, but z is forced to 0 - rather than the midpoint's own
  // averaged z - so the 4 midpoints (a, b, c, d) always form a level
  // center quad (abcd), regardless of the corner's or station's actual
  // elevation, making that quad a stable, flat spot for placing building
  // structures.
  FaceVertex buildMidpointTowardStationWIN3D (FaceVertex corner, FaceVertex station) {
    FaceVertex vtx = new FaceVertex();
    vtx.x = (corner.x + station.x) / 2.0;
    vtx.y = (corner.y + station.y) / 2.0;
    vtx.z = -0.01; // i.e. to avoid Z-fighting with objects ground plane
    vtx.u = (corner.u + station.u) / 2.0;
    vtx.v = (corner.v + station.v) / 2.0;
    vtx.w = (corner.w + station.w) / 2.0;
    return vtx;
  }

  void endWIN3DSphere () {
    WIN3D.graphics.endShape();
  }

  float[] projectEarthVertexForWIN3D (FaceVertex v) {
    return new float[] {
       v.x * overallScale * WIN3D.scale,
      -v.y * overallScale * WIN3D.scale,
       v.z * overallScale * WIN3D.scale
    };
  }

  // subFace's 4 corners are, in order: (Alpha, Beta), (Alpha, Beta -
  // lon_step), (Alpha - lat_step, Beta - lon_step), (Alpha - lat_step,
  // Beta) - see buildSubFace(). So its 4 edges each run along a constant
  // latitude or longitude. Edges landing on a round grid line (see
  // isRoundGridLine()) go into the major (black) batch; every other edge -
  // i.e. the mesh's own finer tessellation lines - goes into the minor
  // (white) batch instead, so a finer lat_step/lon_step is still visible
  // as the actual model tessellation without crowding the round-degree
  // grid itself with extra lines.
  void collectGridEdges (FaceVertex[] subFace, float Alpha, float Beta, ArrayList<float[][]> majorBatch, ArrayList<float[][]> minorBatch) {
    float latTop    = Alpha;
    float latBottom = Alpha - this.lat_step;
    float lonLeft   = Beta - this.lon_step;
    float lonRight  = Beta;

    addGridEdge(latTop,    majorBatch, minorBatch, subFace[0], subFace[1]);
    addGridEdge(latBottom, majorBatch, minorBatch, subFace[2], subFace[3]);
    addGridEdge(lonLeft,   majorBatch, minorBatch, subFace[1], subFace[2]);
    addGridEdge(lonRight,  majorBatch, minorBatch, subFace[3], subFace[0]);
  }

  void addGridEdge (float value, ArrayList<float[][]> majorBatch, ArrayList<float[][]> minorBatch, FaceVertex a, FaceVertex b) {
    ArrayList<float[][]> batch = isRoundGridLine(value, this.gridStepDegrees) ? majorBatch : minorBatch;
    batch.add(new float[][] { projectEarthVertexForWIN3D(a), projectEarthVertexForWIN3D(b) });
  }

  // Strokes every recorded segment in one beginShape(LINES) pass, kept
  // entirely separate from the textured fill pass above and from the
  // other edge batch - they all share the same stroke color/weight within
  // one batch, so there's nothing per-segment lost by batching them, and
  // this way each grid can be toggled/styled independently of the fill and
  // of each other without touching those passes.
  void flushEdgeBatch (ArrayList<float[][]> batch, int strokeColor, float weight) {
    if ((batch == null) || (batch.size() == 0)) return;

    WIN3D.graphics.noFill();
    WIN3D.graphics.strokeWeight(weight);
    WIN3D.graphics.stroke(strokeColor);
    WIN3D.graphics.beginShape(LINES);

    for (int p = 0; p < batch.size(); p++) {
      float[][] seg = batch.get(p);
      WIN3D.graphics.vertex(seg[0][0], seg[0][1], seg[0][2]);
      WIN3D.graphics.vertex(seg[1][0], seg[1][1], seg[1][2]);
    }

    WIN3D.graphics.endShape();
  }

  void writeMaterial (int target_window, String textureLabel, String texturePath, String textureFilename) {
    if (User3D.exporterMaterialLibrary) {
      if (target_window == TypeWindow.HTML) {
        htmlOutput.println("\t\t\t\t<Appearance DEF='" + textureLabel + "'>");
      }
      if (target_window == TypeWindow.OBJ3D) {
        writeMTLHeader();
      }
      if (this.showTexture()) {
        writeTextureMap(target_window, texturePath, textureFilename);
      }
    }

    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t</Appearance>");
    }

    if (target_window == TypeWindow.OBJ3D) {
      if (User3D.exporterMaintainPolygons == 1) {
        obj_lastGroupNumber += 1;
        objOutput.println("g EarthSphere");
      }
      if (User3D.exporterMaterialLibrary) {
        objOutput.println("usemtl EarthSphere");
      }
    }
  }

  void writeMTLHeader () {
    mtlOutput.println("newmtl EarthSphere");
    mtlOutput.println("\tilum 2"); // 0: color+ambient off, 1: color+ambient on, 2: highlight on, etc.
    mtlOutput.println("\tKa 1.000 1.000 1.000"); // ambient
    mtlOutput.println("\tKd 1.000 1.000 1.000"); // diffuse
    mtlOutput.println("\tKs 0.000 0.000 0.000"); // specular
    mtlOutput.println("\tNs 10.00");             // 0-1000 specular exponent
    mtlOutput.println("\tNi 1.500");             // 0.001-10 (glass: 1.5) index of refraction
    mtlOutput.println("\td 1.000");              // 0-1 transparency (d = Tr, or d = 1 - Tr)
    mtlOutput.println("\tTr 1.000");             // 0-1 transparency
    mtlOutput.println("\tTf 1.000 1.000 1.000"); // transmission filter
  }

  void writeTextureMap (int target_window, String texturePath, String textureFilename) {
    String new_Texture_path = Folder_Export3D + "/" + Subfolder_exportMaps + textureFilename;

    if (texturePath.equals("")) {
      // Synthetic/composited mosaic - there's no single source file on
      // disk to copy, so save the in-memory image itself.
      println("Saving composited texture:", new_Texture_path);
      this.cachedTextureImage.save(new_Texture_path);
    } else {
      println("Copying texture:", texturePath, ">", new_Texture_path);
      saveBytes(new_Texture_path, loadBytes(texturePath));
    }

    if (target_window == TypeWindow.OBJ3D) {
      mtlOutput.println("\tmap_Kd " + Subfolder_exportMaps + textureFilename); // diffuse map
      mtlOutput.println("\tmap_d " + Subfolder_exportMaps + textureFilename);  // alpha map
    }
    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t\t<ImageTexture url='" + Subfolder_exportMaps + textureFilename + "'><ImageTexture/>");
    }
  }

  // Builds a single vertex at geographic (a, b), in the same rotated/bumped
  // model space buildSubFace()'s 4 corners live in - i.e. the sphere
  // rotated so the station's own (lat, lon) sits at the model
  // origin/orientation, with elevation baselined against the station (see
  // stationElevationBump in draw()). Extracted out of buildSubFace() so
  // buildStationVertex() can place a single vertex (the station itself)
  // in that same space, e.g. for the triangle fan fillStationGridCell ==
  // -1 draws (see draw()).
  FaceVertex buildVertex (float a, float b,
                                   float CEN_lon, float CEN_lat, float ScaleX, float ScaleY) {
    FaceVertex vtx = new FaceVertex();

    float tb = -((float) STATION.getLongitude());
    float ta = 90 - ((float) STATION.getLatitude());

    if (this.showTexture()) {
      float lon = b - CEN_lon;
      float lat = a - CEN_lat;
      vtx.u = (lon / ScaleX / LONGITUDE_SPAN + 0.5);
      vtx.v = (-lat / ScaleY / LATITUDE_SPAN + 0.5);
    }

    // Bump this vertex outward along its own radial direction (i.e.
    // just extend the sphere's radius for this one vertex) based on the
    // texture pixel under it, so the model isn't perfectly smooth.
    float rawBump = computeElevationBump(a, b);
    double bumpedR = DOUBLE_r_Earth + rawBump;

    double x0 = bumpedR * funcs.cos_ang(b - 90) * funcs.cos_ang(a);
    double y0 = bumpedR * funcs.sin_ang(b - 90) * funcs.cos_ang(a);
    double z0 = bumpedR * funcs.sin_ang(a);

    // rotate so the station's location sits at the model origin/orientation
    double x1 = x0 * funcs.cos_ang(tb) - y0 * funcs.sin_ang(tb);
    double y1 = x0 * funcs.sin_ang(tb) + y0 * funcs.cos_ang(tb);
    double z1 = z0;

    double x2 = x1;
    double y2 = z1 * funcs.sin_ang(ta) + y1 * funcs.cos_ang(ta);
    double z2 = z1 * funcs.cos_ang(ta) - y1 * funcs.sin_ang(ta);

    z2 -= DOUBLE_r_Earth + this.stationElevationBump; // drop the globe below the station

    vtx.x = (float) x2;
    vtx.y = (float) y2;
    vtx.z = (float) z2;
    // Unlike z (which folds in Earth's own curvature - tens of meters
    // just a fraction of a degree from the station, kilometers by a few
    // degrees out), this is real terrain elevation only, relative to the
    // station's own baseline. SHADE.vertexU_Vertex_Elevation()'s palette
    // multiplier (Terrain.colorScaleFactor) is calibrated for that kind of
    // range; feeding it z directly would saturate almost everywhere
    // except right next to the station.
    vtx.w = rawBump - this.stationElevationBump;

    return vtx;
  }

  FaceVertex[] buildSubFace (float Alpha, float Beta,
                                      float CEN_lon, float CEN_lat, float ScaleX, float ScaleY) {
    FaceVertex[] subFace = new FaceVertex[4];

    for (int s = 0; s < 4; s++) {
      float a = Alpha;
      float b = Beta;
      if (s == 2 || s == 3) a -= this.lat_step;
      if (s == 1 || s == 2) b -= this.lon_step;

      subFace[s] = buildVertex(a, b, CEN_lon, CEN_lat, ScaleX, ScaleY);
    }

    return subFace;
  }

  // The station's own (lat, lon), built through the same buildVertex()
  // pipeline as every other vertex - which is exactly what puts it at the
  // model origin (0, 0, 0): buildVertex() rotates so the station's
  // location sits at the model origin/orientation, then drops the globe
  // by DOUBLE_r_Earth + stationElevationBump, and stationElevationBump is
  // itself derived from the station's own coordinate (see draw()).
  FaceVertex buildStationVertex (float CEN_lon, float CEN_lat, float ScaleX, float ScaleY) {
    return buildVertex(((float) STATION.getLatitude()), ((float) STATION.getLongitude()), CEN_lon, CEN_lat, ScaleX, ScaleY);
  }


  void drawFace (int target_window, FaceVertex[] subFace, String textureLabel, int f, int _turn) {
    if (target_window == TypeWindow.HTML) {
      writeFaceHTML(subFace, textureLabel);
      return;
    }
    if (target_window == TypeWindow.OBJ3D) {
      writeFaceOBJ(subFace, f, _turn);
    }
  }

  void writeFaceHTML (FaceVertex[] subFace, String textureLabel) {
    htmlOutput.println("\t\t\t\t<shape>");
    htmlOutput.println("\t\t\t\t\t<Appearance USE='" + textureLabel + "'></Appearance>");

    htmlOutput.print("\t\t\t\t\t<IndexedFaceSet solid='false'"); // force two-sided
    htmlOutput.print(" coordIndex='");
    for (int s = 0; s < subFace.length; s++) {
      if (s > 0) htmlOutput.print(" ");
      htmlOutput.print(nf(s, 0));
    }
    htmlOutput.println(" -1'>");

    htmlOutput.print("\t\t\t\t\t\t<Coordinate point='");
    for (int s = 0; s < subFace.length; s++) {
      if (s > 0) htmlOutput.print(",");
      htmlOutput.print(nf(subFace[s].x, 0, User3D.exporterPrecisionVertex) + " " +
                        nf(subFace[s].y, 0, User3D.exporterPrecisionVertex) + " " +
                        nf(subFace[s].z, 0, User3D.exporterPrecisionVertex));
    }
    htmlOutput.println("'></Coordinate>");

    htmlOutput.print("\t\t\t\t\t\t<TextureCoordinate point='");
    for (int s = 0; s < subFace.length; s++) {
      if (s > 0) htmlOutput.print(",");
      float u = clamp01(subFace[s].u);
      float v = 1 - clamp01(subFace[s].v); // mirroring the image
      HTMLprintVtexture(u, v);
    }
    htmlOutput.println("'></TextureCoordinate>");

    htmlOutput.println("\t\t\t\t\t</IndexedFaceSet>");
    htmlOutput.println("\t\t\t\t</shape>");
  }

  void writeFaceOBJ (FaceVertex[] subFace, int f, int _turn) {
    for (int s = 0; s < subFace.length; s++) {
      float u = clamp01(subFace[s].u);
      float v = clamp01(subFace[s].v);

      if (_turn == 1) {
        OBJprintVertex(subFace[s].x, subFace[s].y, subFace[s].z);
      }
      if (_turn == 2) {
        v = 1 - v; // mirroring the image
        OBJprintVtexture(u, v, 0);
      }
      if (_turn == 3) {
        obj_lastVertexNumber += 1;
        obj_lastVtextureNumber += 1;
      }
    }

    if (_turn == 3) {
      writeOBJfaceSelection(f);
    }
  }

  void writeOBJfaceSelection (int f) {
    String n1_txt = nf(obj_lastVertexNumber - 3, 0);
    String n2_txt = nf(obj_lastVertexNumber - 2, 0);
    String n3_txt = nf(obj_lastVertexNumber - 1, 0);
    String n4_txt = nf(obj_lastVertexNumber - 0, 0);

    String m1_txt = nf(obj_lastVtextureNumber - 3, 0);
    String m2_txt = nf(obj_lastVtextureNumber - 2, 0);
    String m3_txt = nf(obj_lastVtextureNumber - 1, 0);
    String m4_txt = nf(obj_lastVtextureNumber - 0, 0);

    if (User3D.exporterMaintainPolygons == 0) {
      obj_lastGroupNumber += 1;
      objOutput.println("g EarthSphere_" + nf(f, 0));
    }

    obj_lastFaceNumber += 1;
    objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n2_txt + "/" + m2_txt + " " + n3_txt + "/" + m3_txt + " " + n4_txt + "/" + m4_txt);

    if (User3D.exporterDoubleSided) {
      obj_lastFaceNumber += 1;
      objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n4_txt + "/" + m4_txt + " " + n3_txt + "/" + m3_txt + " " + n2_txt + "/" + m2_txt);
    }
  }


  public void to_XML (XML xml) {    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "displaySurface", this.displaySurface);
    XML_setBoolean(parent, "displayTexture", this.displayTexture);
    XML_setFloat(parent, "levelOfDetail", this.levelOfDetail);
  }

  public void from_XML (XML xml) {    XML parent = xml.getChild(this.CLASS_STAMP);
    this.displaySurface = XML_getBoolean(parent, "displaySurface");
    this.displayTexture = XML_getBoolean(parent, "displayTexture");
    this.levelOfDetail = XML_getFloat(parent, "levelOfDetail");
    this.recomputeLevelOfDetailDependents();
  }
}

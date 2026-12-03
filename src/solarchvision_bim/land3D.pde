class Terrain {

  final static String CLASS_STAMP = "terrain";

  boolean loadMesh = true;
  boolean loadTexture = false;

  boolean displaySurface = false;
  boolean displayPoints = false;
  boolean displayTexture = false;
  boolean displayDepth = false;

  int displayTessellation = 0; //0; //2;

  int colorScaleIndex = 1;
  int colorScaleDirection = -1;
  float colorScaleFactor = 0.001;

  float[][][] Mesh;

  float[] Textures_horizontalUnitScale;
  float[] Textures_verticalUnitScale;
  PImage[] Textures_map;
  String[] Textures_path;
  int Textures_num = 0;

  // Real-world (lon/lat) position each texture was originally captured/centered
  // on, decoded from its parent terrain subfolder's name (see
  // decodeTerrainFolderName(), addLandTextureIfElevationJpg()).
  float[] Textures_centerLon;
  float[] Textures_centerLat;

  // Where that original capture center currently sits in the mesh's local
  // (meter) coordinates, i.e. relative to the CURRENT STATION position -
  // see recomputeTextureOffsets(). Zero when the station hasn't moved since
  // download; non-zero after a re-center, which is what lets the existing
  // texture pan across the (re-centered) mesh instead of needing a fresh
  // download for every small latitude/longitude tweak.
  float[] Textures_offsetX;
  float[] Textures_offsetY;

  // Elevation (0.xml, 1.xml, ...) and texture (ELEV_<width>.jpg) files live
  // under Folder_Terrain in a subfolder named "<lat>_<lon>" (encodeDegrees(),
  // 3+6 digits, e.g. "043669998_-079629997") for the station position they
  // were downloaded at - see stationFolder()/decodeTerrainFolderName().
  // Data is only ever loaded from a subfolder within this many meters of the
  // CURRENT station; farther subfolders are ignored entirely (flat mesh /
  // no texture fallback), rather than stretched across a implausible pan.
  final float MAX_TERRAIN_REUSE_DISTANCE_METERS = 1000.0; // ~0.01 degree

  // Polar grid
  int rowCount = 20;
  int columnCount = 24 + 1; // 48 + 1;

  int skipStart = 1;
  int skipEnd = 0;

  // Accumulates every land cell's outline (in WIN3D screen space) while
  // draw(WIN3D) runs, so all of them can be stroked in one batched
  // beginShape(LINES) pass at the end instead of each cell also stroking
  // its own outline as part of its individual beginShape()/endShape() -
  // see beginLandShape()/drawLandSubFace()/flushLandEdgeBatch() below.
  ArrayList<float[][]> winEdgeBatch = null;

  // --- WIN3D retained-mode cache -------------------------------------------
  // Both shaded and textured terrain, EXCEPT displayDepth - with depth
  // walls on, writeLandDepthWalls() draws extra geometry per cell that
  // this cache doesn't track at all, so that combination always falls
  // back to the original live path, unconditionally (see
  // win3DCache_isValid()'s displayDepth check below) - same scoping
  // decision as excluding textured terrain entirely used to be, just
  // narrower now.
  //
  // Textured cells pick their own texture tile per cell
  // (selectLandTextureMap()), and texture() binds once per shape - so
  // quads are chunked PER TILE (win3DCache_quadChunks, keyed by n_Map),
  // not into one shared shape the way shaded-only caching could. n_Map
  // == -1 means "shaded, no texture" when !displayTexture, but means "no
  // tile covers this cell" when displayTexture - in the latter case the
  // cell is drawn noFill() *and* noStroke() (completely invisible; its
  // only visible effect is the gap outline already handled separately
  // via winEdgeBatch/shouldStrokeLandSubFace()), so those quads are
  // skipped from the cache entirely rather than guessing whether mixing
  // fill() and noFill() quads within one QUADS stream would render
  // correctly - see beginLandShape()'s own use of this.
  //
  // winCacheGeneration is bumped inside update_mesh() (full reload) and
  // recomputeTextureOffsets() (texture list reloaded, or just re-panned
  // after the station moves - see its own comment for why the latter
  // matters here specifically now that texture positioning is part of
  // what this cache renders), not by endScene3DChange(): nothing about this
  // class's own geometry depends on allFaces/allModel1Ds/etc edits, only
  // on the terrain mesh/textures themselves actually changing.
  int winCacheGeneration = 0;

  PShape win3DCache = null;
  ArrayList<float[][]> win3DCache_edgeBatch = null;
  int win3DCache_builtGeneration = -1;
  int win3DCache_shadingMode = -1;
  int win3DCache_displayTessellation = -1;
  int win3DCache_skipStart = Integer.MIN_VALUE;
  int win3DCache_skipEnd = Integer.MIN_VALUE;
  boolean win3DCache_displayTexture = false;
  int win3DCache_PAL_type = -1;
  int win3DCache_PAL_direction = 0;
  float win3DCache_PAL_multiplier = -1;
  int win3DCache_impactDisplayDay = Integer.MIN_VALUE;
  boolean win3DCache_allFacesDisplayEdges = true;

  boolean win3DCache_isValid (int PAL_type, int PAL_direction, float PAL_multiplier) {
    if (this.displayTexture && this.displayDepth) return false; // depth walls are never cached - always rebuilt live
    return this.win3DCache != null &&
      this.win3DCache_builtGeneration        == this.winCacheGeneration &&
      this.win3DCache_shadingMode            == WIN3D.shadingMode &&
      this.win3DCache_displayTessellation    == this.displayTessellation &&
      this.win3DCache_skipStart              == this.skipStart &&
      this.win3DCache_skipEnd                == this.skipEnd &&
      this.win3DCache_displayTexture         == this.displayTexture &&
      this.win3DCache_PAL_type               == PAL_type &&
      this.win3DCache_PAL_direction          == PAL_direction &&
      this.win3DCache_PAL_multiplier         == PAL_multiplier &&
      this.win3DCache_impactDisplayDay       == impactDisplayDay &&
      this.win3DCache_allFacesDisplayEdges   == allFaces.displayEdges;
  }

  void win3DCache_recordState (int PAL_type, int PAL_direction, float PAL_multiplier) {
    this.win3DCache_builtGeneration      = this.winCacheGeneration;
    this.win3DCache_shadingMode          = WIN3D.shadingMode;
    this.win3DCache_displayTessellation  = this.displayTessellation;
    this.win3DCache_skipStart            = this.skipStart;
    this.win3DCache_skipEnd              = this.skipEnd;
    this.win3DCache_displayTexture       = this.displayTexture;
    this.win3DCache_PAL_type             = PAL_type;
    this.win3DCache_PAL_direction        = PAL_direction;
    this.win3DCache_PAL_multiplier       = PAL_multiplier;
    this.win3DCache_impactDisplayDay     = impactDisplayDay;
    this.win3DCache_allFacesDisplayEdges = allFaces.displayEdges;
  }

  // Transient state used only while actually rebuilding the cache (see
  // draw()'s own use of win3DCache_rebuilding) - not part of the cache
  // itself. Quads are chunked the same way faces.pde's/model1Ds.pde's
  // caches are, for the same reason: one shape holding the whole terrain
  // mesh would need one huge, doubling-reallocated vertex buffer for a
  // large enough grid. Keyed by n_Map (-1 for the shaded/no-texture
  // bucket, 0..Textures_num-1 for a specific tile) so each chunk can bind
  // its own texture() once, rather than one shared chunk set.
  final int WIN3D_CACHE_CHUNK_POLYGONS = 10000;
  boolean win3DCache_rebuilding = false;
  PShape win3DCache_buildingGroup = null;
  HashMap<Integer, PShape> win3DCache_quadChunks = new HashMap<Integer, PShape>();
  HashMap<Integer, Integer> win3DCache_quadChunkCounts = new HashMap<Integer, Integer>();
  PShape win3DCache_currentChunk = null; // the specific chunk the quad currently being emitted (by renderLandVertexShaded()/renderLandVertexTextured()) belongs to - null means "don't cache this quad" (see beginLandShape()'s own comment)

  PShape win3DCache_getQuadChunk (int n_Map) {
    PShape chunk = this.win3DCache_quadChunks.get(n_Map);
    Integer countObj = this.win3DCache_quadChunkCounts.get(n_Map);
    int count = (countObj == null) ? 0 : countObj;

    if ((chunk == null) || (count >= WIN3D_CACHE_CHUNK_POLYGONS)) {
      if (chunk != null) {
        chunk.endShape();
        this.win3DCache_buildingGroup.addChild(chunk);
      }
      chunk = createShape();
      chunk.beginShape(QUADS);
      chunk.noStroke();
      if (n_Map != -1) {
        chunk.texture(this.Textures_map[n_Map]);
      }
      this.win3DCache_quadChunks.put(n_Map, chunk);
      count = 0;
    }

    count++;
    this.win3DCache_quadChunkCounts.put(n_Map, count);
    return chunk;
  }

  void win3DCache_flushAllQuadChunks () {
    for (Integer key : this.win3DCache_quadChunks.keySet()) {
      PShape chunk = this.win3DCache_quadChunks.get(key);
      if (chunk != null) {
        chunk.endShape();
        this.win3DCache_buildingGroup.addChild(chunk);
      }
    }
    this.win3DCache_quadChunks.clear();
    this.win3DCache_quadChunkCounts.clear();
  }

  void update_textures () {
    this.Textures_horizontalUnitScale = new float[0];
    this.Textures_verticalUnitScale = new float[0];
    this.Textures_centerLon = new float[0];
    this.Textures_centerLat = new float[0];
    this.Textures_map = new PImage[0];
    this.Textures_path = new String[0];
    this.Textures_num = 0;
    this.displayTexture = false;

    try {
      String[] folders = findNearbyTerrainFolders();

      // "<filename>\t<folder>" so a plain alphabetical sort orders every
      // candidate, across all qualifying folders, by its zero-padded width
      // first (same trick the old flat layout relied on) and by folder only
      // as a tiebreaker.
      String[] entries = new String[0];
      for (int f = 0; f < folders.length; f++) {
        String[] filenames = OPESYS.getFiles(folders[f]);
        if (filenames == null) continue;
        for (int i = 0; i < filenames.length; i++) {
          entries = (String[]) append(entries, filenames[i] + "\t" + folders[f]);
        }
      }
      entries = sort(entries);

      for (int i = 0; i < entries.length; i++) {
        String[] parts = split(entries[i], '\t');
        addLandTextureIfElevationJpg(parts[1], parts[0]);
      }
    }
    catch (Exception e) {
      println("\nERROR: loading terrain texture maps");
    }

    this.recomputeTextureOffsets();
    view_changed();
  }

  // Called whenever the texture list is (re)loaded (update_textures(), above)
  // and whenever the station is re-centered (update_station.pde -> update_mesh()
  // -> update_textures() already runs this), so a texture downloaded for an
  // earlier station position keeps tracking its true lon/lat location as the
  // mesh's local origin (the station) moves - it pans instead of going stale.
  void recomputeTextureOffsets () {
    this.winCacheGeneration++;

    this.Textures_offsetX = new float[this.Textures_num];
    this.Textures_offsetY = new float[this.Textures_num];
    for (int i = 0; i < this.Textures_num; i++) {
      float[] XY = funcs.convert_lonlat2XY(((float) STATION.getLongitude()), ((float) STATION.getLatitude()), this.Textures_centerLon[i], this.Textures_centerLat[i]);
      this.Textures_offsetX[i] = XY[0];
      this.Textures_offsetY[i] = XY[1];
    }
  }

  // folder is the full path of one of findNearbyTerrainFolders()'s results -
  // its name has already passed decodeTerrainFolderName(), so the capture
  // center it implies is trusted without re-checking distance here.
  void addLandTextureIfElevationJpg (String folder, String filename) {
    println(filename);

    int L = filename.length();
    if (L <= 9) return; // shorter than "ELEV_" (5) + 1 digit + ".jpg" (4)
    String extension = filename.substring(L - 4, L);
    if (!extension.toLowerCase().equals(".jpg")) return;
    if (!filename.toUpperCase().startsWith("ELEV_")) return;

    float[] lonLat = decodeTerrainFolderName(new File(folder).getName());
    if (lonLat == null) return; // shouldn't happen - folder already passed this check once

    String dir = folder + "/" + filename;
    String widthStr = filename.substring(5, L - 4); // strip "ELEV_" and ".jpg"

    this.Textures_path = (String[]) concat(this.Textures_path, new String[] { dir });
    this.Textures_centerLat = (float[]) concat(this.Textures_centerLat, new float[] { lonLat[1] });
    this.Textures_centerLon = (float[]) concat(this.Textures_centerLon, new float[] { lonLat[0] });

    float u = float(widthStr);
    float v = u;

    PImage image = loadImage(dir);
    this.Textures_map = (PImage[]) concat(this.Textures_map, new PImage[] { image });

    int w = image.width;
    int h = image.height;
    if ((w < h) && (h != 0)) u *= w / (1.0 * h);
    if ((w > h) && (w != 0)) v *= h / (1.0 * w);

    this.Textures_horizontalUnitScale = (float[]) concat(this.Textures_horizontalUnitScale, new float[] { u });
    this.Textures_verticalUnitScale = (float[]) concat(this.Textures_verticalUnitScale, new float[] { v });

    this.Textures_num += 1;
    this.displayTexture = true;
  }

  void update_mesh () {
    this.winCacheGeneration++;

    this.Mesh = new float[this.rowCount][this.columnCount][3];
    for (int i = 0; i < this.rowCount; i++) {
      for (int j = 0; j < this.columnCount; j++) {
        java.util.Arrays.fill(this.Mesh[i][j], FLOAT_undefined);
      }
    }

    boolean using_default_mesh = false;
    try {
      if (this.loadMesh) {
        if(loadMeshFromFiles()) {
          normalizeMeshElevation();
        } else {
          // loadMeshFromFiles() can legitimately return false (e.g. no
          // terrain subfolder within MAX_TERRAIN_REUSE_DISTANCE_METERS of
          // the current station) without throwing - that case needs the
          // flat mesh fallback too, or this.Mesh is left full of
          // FLOAT_undefined placeholder coordinates.
          using_default_mesh = true;
        }
      }
    }
    catch (Exception e) {
      println("Warning: problem in loading topography from file.");
      using_default_mesh = true;
    }

    if (using_default_mesh) {
      println("\nUsing default flat mesh:");
      this.flat_mesh();
    }

    this.update_textures();
  }

  boolean loadMeshFromFiles () {
    // avoid error running headless tests
    if(Folder_Terrain == null) return false;

    String[] folders = findNearbyTerrainFolders();
    if (folders.length == 0) return false; // nothing close enough - flat mesh fallback

    String folder = folders[0]; // nearest

    for (int i = 0; i < this.rowCount; i++) {
      XML FileALL = loadXML(folder + "/" + nf(i, 0) + ".xml");
      XML[] children0 = FileALL.getChildren("result");

      for (int j = 0; j < this.columnCount; j++) {
        String txt_elevation = children0[j].getChild("elevation").getContent();
        XML[] children1 = children0[j].getChildren("location");
        String txt_latitude = children1[0].getChild("lat").getContent();
        String txt_longitude = children1[0].getChild("lng").getContent();

        double _lon = Double.parseDouble(txt_longitude);
        double _lat = Double.parseDouble(txt_latitude);
        float[] XY = funcs.convert_lonlat2XY(((float) STATION.getLongitude()), ((float) STATION.getLatitude()), _lon, _lat);

        this.Mesh[i][j][0] = XY[0];
        this.Mesh[i][j][1] = XY[1];
        this.Mesh[i][j][2] = float(txt_elevation);
      }
    }
    return true;
  }

  void normalizeMeshElevation () {
    float h = this.Mesh[0][0][2] + HeightAboveGround;
    for (int i = 0; i < this.rowCount; i++) {
      for (int j = 0; j < this.columnCount; j++) {
        this.Mesh[i][j][2] -= h;
      }
    }
  }

  void flat_mesh () {
    this.Mesh = new float[this.rowCount][this.columnCount][3];
    for (int i = 0; i < this.rowCount; i++) {
      for (int j = 0; j < this.columnCount; j++) {
        double[] LON_LAT = getLandGrid(i, j);
        float[] XY = funcs.convert_lonlat2XY(((float) STATION.getLongitude()), ((float) STATION.getLatitude()), LON_LAT[0], LON_LAT[1]);
        this.Mesh[i][j][0] = XY[0];
        this.Mesh[i][j][1] = XY[1];
        this.Mesh[i][j][2] = 0;
      }
    }
    this.loadMesh = true;
  }

  double[] getLandGrid (int i, int j) {
    double stp_lat = 1.0 / 2224.5968; // equals to 50m
    double stp_lon = stp_lat / funcs.cos_ang(((float) STATION.getLatitude()));

    float q = pow(2, 0.5);
    float t = j * 360.0 / (this.columnCount - 1);
    float r = (i > 0) ? pow(q, i - 1) : 0;

    double _lon = STATION.getLongitude() + stp_lon * r * funcs.cos_ang(t);
    double _lat = STATION.getLatitude() + stp_lat * r * funcs.sin_ang(t);

    return new double[] { _lon, _lat };
  }

  // Appends one row to a Markdown reference file (textures.md / elevations.md)
  // directly under Folder_Terrain - not per-subfolder, since the point is a
  // single running index across every position this project has ever
  // downloaded data for. Writes a header table the first time the file is
  // touched. the_target is the full path of the file that was just
  // successfully saved (used only to pull out its subfolder/file names for
  // the row); url must already have any API key stripped out - callers are
  // responsible for that, same as the existing println scrubbing.
  void appendTerrainReference (String refFileName, String the_target, String source, String url) {
    try {
      File saved = new File(the_target);
      String folderName = saved.getParentFile().getName();
      String fileName = saved.getName();
      String refPath = Folder_Terrain + "/" + refFileName;

      boolean isNew = !(new File(refPath).isFile());
      java.io.FileWriter writer = new java.io.FileWriter(refPath, true); // append
      if (isNew) {
        String title = refFileName.replace(".md", "");
        writer.write("# Terrain " + title + "\n\n");
        writer.write("Auto-generated log of successfully downloaded terrain " + title + " for this project, one row per file actually saved to disk.\n\n");
        writer.write("| Folder | File | Source | URL |\n");
        writer.write("|---|---|---|---|\n");
      }
      writer.write("| " + folderName + " | " + fileName + " | " + source + " | " + url + " |\n");
      writer.close();
    }
    catch (Exception e) {
      println("WARNING: could not update terrain reference file:", refFileName);
    }
  }

  void download_mesh () {
    showWaitCursor();

    println("\nDownloading Terrain Mesh. Please wait...");

    this.Mesh = new float[this.rowCount][this.columnCount][3];

    String folder = stationFolder();

    float printed_Progress = 0;
    boolean aborted = false;

    // Same console-bar/ProgressWindow shape as import_objects_OBJ()'s own
    // (importObj.pde, showImportProgress) - a plain single-threaded loop,
    // here over rowCount network downloads instead of file lines/
    // entities, on the calling thread, so the only way to show progress
    // during it is this same manual throttle-and-paint trick.
    ProgressWindow terrainMeshProgressWindow = (showTerrainMeshDownloadProgress && canShowProgressWindow()) ? new ProgressWindow("\nDownloading Terrain Mesh") : null;
    if (terrainMeshProgressWindow != null) terrainMeshProgressWindow.setVisible(true);

    try {
      for (int i = 0; i < this.rowCount; i++) {
        // Esc, caught by terrainMeshProgressWindow's own Toolkit-level
        // listener (progressWindow.pde) regardless of which window has
        // focus - checked before this row's own network request, not
        // after.
        if ((terrainMeshProgressWindow != null) && terrainMeshProgressWindow.abortRequested) {
          echoAbortProgress();
          aborted = true;
          break;
        }

        if (control != USER_AUTO) {
          float Progress = 100 * i / float(this.rowCount);
          int delta = (int) floor(Progress - printed_Progress);
          if (delta >= 1) {
            printProgressBarChunk(delta);
            printed_Progress = floor(Progress);
            if (terrainMeshProgressWindow != null) terrainMeshProgressWindow.updateFraction(Progress / 100.0f);
          }
        }

        String the_target = folder + "/" + nf(i, 0) + ".xml";
        File dir = new File(the_target);
        if (dir.isFile()) continue;

        double[] LAT_ROW = new double[this.columnCount];
        double[] LON_ROW = new double[this.columnCount];
        for (int j = 0; j < this.columnCount; j++) {
          double[] LON_LAT = getLandGrid(i, j);
          LON_ROW[j] = LON_LAT[0];
          LAT_ROW[j] = LON_LAT[1];
        }

        if (!downloadElevationRow_OpenMeteo(the_target, LAT_ROW, LON_ROW)) {
          downloadElevationRow_TerrainTap(the_target, LAT_ROW, LON_ROW);
        }
      }
    } finally {
      if (terrainMeshProgressWindow != null) terrainMeshProgressWindow.dispose();
    }

    if (!aborted) {
      int remaining = (int) floor(100 - printed_Progress);
      printProgressBarChunk(remaining);
      println();
    }

    this.loadMesh = true;
    this.update_mesh();

    if (!aborted) println("Terrain Mesh downloaded.");

    showArrowCursor();
  }

  // Free, key-less primary elevation source: Open-Meteo's Elevation API
  // (Copernicus GLO-90, 90m resolution; up to 100 coordinates per request -
  // this.columnCount, currently 25, is well within that). On success, writes
  // the SAME TerrainTap-shaped XML that loadMeshFromFiles() already parses
  // (<result><elevation>.../<location><lat>/<lng></...), so no other code
  // needs to know or care which source actually answered.
  boolean downloadElevationRow_OpenMeteo (String the_target, double[] LAT_ROW, double[] LON_ROW) {
    StringBuilder latCsv = new StringBuilder();
    StringBuilder lonCsv = new StringBuilder();
    for (int j = 0; j < LAT_ROW.length; j++) {
      if (j > 0) { latCsv.append(','); lonCsv.append(','); }
      latCsv.append(LAT_ROW[j]);
      lonCsv.append(LON_ROW[j]);
    }

    String the_link = "https://api.open-meteo.com/v1/elevation?latitude=" + latCsv + "&longitude=" + lonCsv;
    println("Try downloading (Open-Meteo): " + the_link);
    try {
      JSONObject json = loadJSONObject(the_link);
      if (json == null || json.hasKey("error")) return false;

      JSONArray elevations = json.getJSONArray("elevation");
      if (elevations == null || elevations.size() != LAT_ROW.length) return false;

      StringBuilder xml = new StringBuilder("<results>\n");
      for (int j = 0; j < LAT_ROW.length; j++) {
        xml.append("<result><elevation>").append(elevations.getFloat(j)).append("</elevation>")
           .append("<location><lat>").append(LAT_ROW[j]).append("</lat><lng>").append(LON_ROW[j]).append("</lng></location>")
           .append("</result>\n");
      }
      xml.append("</results>\n");

      saveBytes(the_target, xml.toString().getBytes());
      appendTerrainReference("elevations.md", the_target, "Open-Meteo", the_link);
      return true;
    }
    catch (Exception e) {
      println("Open-Meteo elevation request failed, falling back to TerrainTap:", e.getMessage());
      return false;
    }
  }

  // Fallback elevation source, used only if Open-Meteo fails. Needs
  // TERRAINTAP_API_KEY set (see load_env.pde).
  void downloadElevationRow_TerrainTap (String the_target, double[] LAT_ROW, double[] LON_ROW) {
    String the_link = "";
    for (int j = 0; j < LAT_ROW.length; j++) {
      the_link += the_link.equals("") ? "https://api.terraintap.com/elevation/xml?locations=" : "%7C"; // "|"
      the_link += nf((float) LAT_ROW[j], 0, 5) + "," + nf((float) LON_ROW[j], 0, 5);
    }

    println("Try downloading (TerrainTap): " + the_link); // don't show the API_KEY
    try {
      saveBytes(the_target, loadBytes(the_link + "&key=" + TERRAINTAP_API_KEY));
      appendTerrainReference("elevations.md", the_target, "TerrainTap", the_link); // link only, no API_KEY
    }
    catch (Exception e) {
      println("LINK NOT AVAILABLE:", the_link); // don't show the API_KEY
    }
  }

  // nf() uses the JVM's default locale, which on many systems formats
  // decimals with a comma ("43,650000") instead of a period - harmless in
  // most places this codebase calls nf(), but would be fatal for a filename
  // token that gets parsed back later. Used below for the (non-filename)
  // bbox URL, where an actual decimal point is required.
  String nfDot (float v, int left, int right) {
    return nf(v, left, right).replace(",", ".");
  }

  // Fixed-width, dot-free lat/lon encoding for filenames - matches the
  // convention already used elsewhere in this repo, e.g.
  // input/images/worldmap/A_180000_-090000_-180000_090000_EN_FR_.jpg.
  // 43.669998 with (wholeDigits=3, fracDigits=6) -> "043669998";
  // -79.629997 -> "-079629997". Rounds the WHOLE value to the target
  // precision in one step (via integer micro-degrees) rather than
  // formatting the integer and fractional parts separately, so a
  // fractional part that rounds up to e.g. "1000000" correctly carries
  // into the whole part instead of overflowing fracDigits.
  // Being plain digits (no '.', no ','), this also sidesteps nf()'s
  // locale-dependent decimal separator entirely.
  String encodeDegrees (float v, int wholeDigits, int fracDigits) {
    String sign = (v < 0) ? "-" : "";
    double absVal = Math.abs(v);
    long scale = (long) Math.pow(10, fracDigits);
    long micro = Math.round(absVal * scale);
    long whole = micro / scale;
    long frac = micro % scale;
    return sign + nf((int) whole, wholeDigits) + nf((int) frac, fracDigits);
  }

  // Inverse of encodeDegrees().
  float decodeDegrees (String s, int wholeDigits, int fracDigits) {
    boolean negative = s.startsWith("-");
    String digits = negative ? s.substring(1) : s;
    int whole = int(digits.substring(0, wholeDigits));
    int frac = int(digits.substring(wholeDigits, wholeDigits + fracDigits));
    float value = whole + (frac / (float) Math.pow(10, fracDigits));
    return negative ? -value : value;
  }

  // The subfolder name (not full path) a download at the given lat/lon would
  // live under, e.g. "043669998_-079629997".
  String terrainFolderName (float lat, float lon) {
    return encodeDegrees(lat, 3, 6) + "_" + encodeDegrees(lon, 3, 6);
  }

  // Full path of the subfolder for the CURRENT station - where new downloads
  // (download_mesh(), download_textures()) get written.
  String stationFolder () {
    return Folder_Terrain + "/" + terrainFolderName(((float) STATION.getLatitude()), ((float) STATION.getLongitude()));
  }

  // Inverse of terrainFolderName(): decodes a subfolder's name back into
  // {lon, lat}, or null if it isn't one of ours (wrong shape, stray folder,
  // etc.) - callers skip it rather than fail.
  float[] decodeTerrainFolderName (String name) {
    String[] parts = split(name, '_');
    if (parts.length != 2) return null;
    try {
      float lat = decodeDegrees(parts[0], 3, 6);
      float lon = decodeDegrees(parts[1], 3, 6);
      return new float[] { lon, lat };
    }
    catch (Exception e) {
      return null;
    }
  }

  // Every subfolder of Folder_Terrain within MAX_TERRAIN_REUSE_DISTANCE_METERS
  // of the CURRENT station, nearest first. Both loadMeshFromFiles() (which
  // uses just the nearest) and update_textures() (which uses all of them)
  // go through this, so "don't load data that's too far from the station"
  // is enforced in exactly one place.
  String[] findNearbyTerrainFolders () {
    java.util.ArrayList<String> paths = new java.util.ArrayList<String>();
    java.util.ArrayList<Float> distances = new java.util.ArrayList<Float>();

    if (Folder_Terrain == null) return new String[0];
    File[] entries = new File(Folder_Terrain).listFiles();
    if (entries == null) return new String[0];

    for (File entry : entries) {
      if (!entry.isDirectory()) continue;

      float[] lonLat = decodeTerrainFolderName(entry.getName());
      if (lonLat == null) continue;

      float[] XY = funcs.convert_lonlat2XY(((float) STATION.getLongitude()), ((float) STATION.getLatitude()), lonLat[0], lonLat[1]);
      float distance = (float) Math.hypot(XY[0], XY[1]);
      if (distance > MAX_TERRAIN_REUSE_DISTANCE_METERS) continue;

      paths.add(Folder_Terrain + "/" + entry.getName());
      distances.add(distance);
    }

    // Candidate lists are tiny (a handful of folders at most), so a plain
    // selection sort by distance is simpler than pulling in a comparator.
    for (int a = 0; a < paths.size(); a++) {
      int nearest = a;
      for (int b = a + 1; b < paths.size(); b++) {
        if (distances.get(b) < distances.get(nearest)) nearest = b;
      }
      if (nearest != a) {
        String tmpPath = paths.get(a); paths.set(a, paths.get(nearest)); paths.set(nearest, tmpPath);
        Float tmpDist = distances.get(a); distances.set(a, distances.get(nearest)); distances.set(nearest, tmpDist);
      }
    }

    return paths.toArray(new String[0]);
  }

  void download_textures () {
    showWaitCursor();

    println("\nDownloading Terrain Texture. Please wait...");

    float[] ratios = {
      1128.497220, 2256.994440, 4513.988880, 9027.977761, 18055.95552,
      36111.91104, 72223.82209, 144447.6442, 288895.2884, 577790.5767,
      1155581.153, 2311162.307, 4622324.614, 9244649.227, 18489298.45,
      36978596.91, 73957193.82, 147914387.6, 295828775.3, 591657550.5
    };

    String folder = stationFolder();

    int totalTiles = 10 - 2 + 1; // the real i=2..10 range actually worked below, not the full 0..15 loop
    int done = 0;
    float printed_Progress = 0;
    boolean aborted = false;

    // Same console-bar/ProgressWindow shape as import_objects_OBJ()'s own
    // (importObj.pde, showImportProgress) - a plain single-threaded loop,
    // here over a fixed set of zoom-ring tile network downloads instead
    // of file lines/entities, on the calling thread, so the only way to
    // show progress during it is this same manual throttle-and-paint
    // trick.
    ProgressWindow terrainTextureProgressWindow = (showTerrainTextureDownloadProgress && canShowProgressWindow()) ? new ProgressWindow("\nDownloading Terrain Texture") : null;
    if (terrainTextureProgressWindow != null) terrainTextureProgressWindow.setVisible(true);

    try {
      for (int i = 0; i <= 15; i++) {
        // Esc, caught by terrainTextureProgressWindow's own Toolkit-level
        // listener (progressWindow.pde) regardless of which window has
        // focus - checked before this tile's own network request, not
        // after, and ahead of the skip-range continues below so it isn't
        // delayed by however many of those happen to run first.
        if ((terrainTextureProgressWindow != null) && terrainTextureProgressWindow.abortRequested) {
          echoAbortProgress();
          aborted = true;
          break;
        }

        if (i < 2) continue; // skip too close
        if (i > 10) continue; // skip too far

        if (control != USER_AUTO) {
          float Progress = 100 * done / float(totalTiles);
          int delta = (int) floor(Progress - printed_Progress);
          if (delta >= 1) {
            printProgressBarChunk(delta);
            printed_Progress = floor(Progress);
            if (terrainTextureProgressWindow != null) terrainTextureProgressWindow.updateFraction(Progress / 100.0f);
          }
        }
        done += 1;

        float widthMeters = 0.05 * ratios[i];
        String the_target = folder + "/ELEV_" + nf(int(widthMeters), 7) + ".jpg";
        File dir = new File(the_target);
        if (dir.isFile()) continue;

        double[] bbox = satelliteBBoxForWidth(widthMeters);
        String esri_link = "https://services.arcgisonline.com/arcgis/rest/services/World_Imagery/MapServer/export"
          + "?bbox=" + nfDot((float) bbox[0], 0, 6) + "," + nfDot((float) bbox[1], 0, 6) + "," + nfDot((float) bbox[2], 0, 6) + "," + nfDot((float) bbox[3], 0, 6)
          + "&bboxSR=4326&imageSR=4326&size=640,640&format=jpg&f=image";
        println("Try downloading: " + esri_link);
        try {
          saveBytes(the_target, loadBytes(esri_link));
          appendTerrainReference("textures.md", the_target, "Esri World Imagery", esri_link);
        }
        catch (Exception e) {
          println("LINK NOT AVAILABLE:", esri_link);

          // Fallback: Google Static Maps now requires a billed API key (free tier retired).
          // Only attempted if GOOGLE_STATIC_MAPS_API_KEY was set via .env.
          if (!GOOGLE_STATIC_MAPS_API_KEY.equals("")) {
            String google_link = "https://maps.googleapis.com/maps/api/staticmap?center=" + nfDot(((float) STATION.getLatitude()), 0, 5) + "," + nfDot(((float) STATION.getLongitude()), 0, 5) + "&zoom=" + nf(20 - i, 0) + "&size=640x640&maptype=satellite&format=jpg";
            println("Try downloading (fallback): " + google_link); // don't show the API_KEY
            try {
              saveBytes(the_target, loadBytes(google_link + "&key=" + GOOGLE_STATIC_MAPS_API_KEY));
              appendTerrainReference("textures.md", the_target, "Google Static Maps (fallback)", google_link); // link only, no API_KEY
            }
            catch (Exception e2) {
              println("LINK NOT AVAILABLE (fallback):", google_link); // don't show the API_KEY
            }
          }
        }
      }
    } finally {
      if (terrainTextureProgressWindow != null) terrainTextureProgressWindow.dispose();
    }

    if (!aborted) {
      int remaining = (int) floor(100 - printed_Progress);
      printProgressBarChunk(remaining);
      println();
    }

    this.loadTexture = true;
    this.update_textures();

    if (!aborted) println("Terrain Texture downloaded.");

    showArrowCursor();
  }

  // Free, key-less replacement for Google's (now paid) Static Maps API: Esri's
  // World Imagery MapServer "export" endpoint takes a lat/lon bounding box
  // instead of a center+zoom pair, so we derive that box directly from the
  // ground width (in meters) that this texture tile is meant to cover - the
  // same width already encoded in the ELEV_ filename/u-v texture scale above -
  // using the same lon/lat <-> meters convention as Functions.convert_lonlat2XY().
  double[] satelliteBBoxForWidth (double widthMeters) {
    double half = widthMeters / 2.0;
    double lat = STATION.getLatitude();
    double lon = STATION.getLongitude();

    double dLat = half * 180.0 / (PI * DOUBLE_r_Earth);
    double dLon = half * 180.0 / (PI * DOUBLE_r_Earth * funcs.cos_ang((float) lat));

    return new double[] { lon - dLon, lat - dLat, lon + dLon, lat + dLat }; // minLon, minLat, maxLon, maxLat
  }

  boolean shouldDraw (int target_window) {
    if (!this.displaySurface || !this.loadMesh) return false;
    if (target_window == TypeWindow.STUDY) return false;
    if (target_window == TypeWindow.WORLD) return false;
    return true;
  }

  float[][] landCellBaseVertices (int i, int j) {
    return new float[][] {
      { this.Mesh[i][j][0],     this.Mesh[i][j][1],     this.Mesh[i][j][2] },
      { this.Mesh[i+1][j][0],   this.Mesh[i+1][j][1],   this.Mesh[i+1][j][2] },
      { this.Mesh[i+1][j+1][0], this.Mesh[i+1][j+1][1], this.Mesh[i+1][j+1][2] },
      { this.Mesh[i][j+1][0],   this.Mesh[i][j+1][1],   this.Mesh[i][j+1][2] }
    };
  }

  void draw (int target_window) {
    if (!shouldDraw(target_window)) return;

    boolean isWin3D = (target_window == TypeWindow.WIN3D);

    int PAL_type = SHADE.get_PAL_type();
    int PAL_direction = SHADE.get_PAL_direction();
    float PAL_multiplier = SHADE.get_PAL_multiplier();

    if (isWin3D && this.win3DCache_isValid(PAL_type, PAL_direction, PAL_multiplier)) {
      WIN3D.graphics.shape(this.win3DCache);

      if (this.win3DCache_edgeBatch != null) {
        this.winEdgeBatch = this.win3DCache_edgeBatch;
        flushLandEdgeBatch(); // draws live from the cached list, then only nulls the winEdgeBatch field - win3DCache_edgeBatch keeps its own reference
      }

      this.drawTerrainVertices(); // independent of the geometry cache - cheap, opt-in, always live
      return;
    }

    // Rebuilding (or displayDepth, which is never cached - see
    // win3DCache_isValid()): the walk below runs exactly as it always
    // did, with a few extra lines at the actual WIN3D.graphics.* call
    // sites (beginLandShape()/renderLandVertexShaded()/
    // renderLandVertexTextured()) to also record into the cache in
    // parallel, gated by win3DCache_rebuilding.
    this.win3DCache_rebuilding = isWin3D && !(this.displayTexture && this.displayDepth);
    if (this.win3DCache_rebuilding) {
      this.win3DCache_buildingGroup = createShape(GROUP);
      this.win3DCache_quadChunks.clear();
      this.win3DCache_quadChunkCounts.clear();
    }

    if (target_window == TypeWindow.WIN3D) this.winEdgeBatch = new ArrayList<float[][]>();

    if (User3D.exporterMaterialLibrary) {
      writeTerrainMaterials(target_window);
    }

    if ((target_window == TypeWindow.LandGap) || (target_window == TypeWindow.TerrainMesh)) {
      beginLandGroup();
    }

    int i_start = this.skipStart;
    int i_end = this.rowCount - 1 - this.skipEnd;
    if (target_window == TypeWindow.LandGap) {
      i_start = 0;
      i_end = this.skipStart;
      target_window = TypeWindow.TerrainMesh; // the rest of the logic is the same as TerrainMesh
    }

    num_vertices_added = 0;
    int end_turn = (target_window == TypeWindow.OBJ3D) ? 3 : 1;

    for (int _turn = 1; _turn <= end_turn; _turn++) {
      if ((target_window == TypeWindow.OBJ3D) && (_turn == 3) && this.displayTexture) {
        obj_lastGroupNumber += 1;
        objOutput.println("g TerrainMap");
      }

      int tessellation = this.displayTessellation;
      if (target_window == TypeWindow.TerrainMesh) tessellation = 0;

      int totalNumberOfSubs = 1;
      if (tessellation > 0) totalNumberOfSubs = 4 * int(funcs.roundTo(pow(4, tessellation - 1), 1)); // x4: a LAND cell has 4 points

      for (int i = i_start; i < i_end; i++) {
        drawLandRow(target_window, i, tessellation, totalNumberOfSubs, _turn, PAL_type, PAL_direction, PAL_multiplier);
      }
    }

    if (target_window == TypeWindow.OBJ3D) {
      obj_lastVertexNumber += num_vertices_added;
      obj_lastVtextureNumber += num_vertices_added;
    }

    if (target_window == TypeWindow.WIN3D) {
      drawTerrainVertices();

      if (this.win3DCache_rebuilding) {
        this.win3DCache_edgeBatch = this.winEdgeBatch; // capture the reference before flushLandEdgeBatch() nulls the field below
      }

      flushLandEdgeBatch();
    }

    if (target_window == TypeWindow.TerrainMesh) {
      Select3D.groupSelection = new int[1];
      Select3D.groupSelection[0] = allGroups.num - 1;
      Modify3D.weldObjectsVertices_Selection(0);
    }

    if (this.win3DCache_rebuilding) {
      this.win3DCache_flushAllQuadChunks();
      this.win3DCache = this.win3DCache_buildingGroup;
      this.win3DCache_buildingGroup = null;
      this.win3DCache_recordState(PAL_type, PAL_direction, PAL_multiplier);
      this.win3DCache_rebuilding = false;
    }
  }

  void writeTerrainMaterials (int target_window) {
    for (int n_Map = 0; n_Map < this.Textures_num; n_Map++) {
      if (target_window == TypeWindow.HTML) {
        htmlOutput.println("\t\t\t\t<Appearance DEF='TerrainMap" + nf(n_Map, 0) + "'>");
      }

      if (target_window == TypeWindow.OBJ3D) {
        mtlOutput.println("newmtl TerrainMap" + nf(n_Map, 0));
        mtlOutput.println("\tilum 2");
        mtlOutput.println("\tKa 1.000 1.000 1.000");
        mtlOutput.println("\tKd 1.000 1.000 1.000");
        mtlOutput.println("\tKs 0.000 0.000 0.000");
        mtlOutput.println("\tNs 10.00");
        mtlOutput.println("\tNi 1.500");
        mtlOutput.println("\td 1.000");
        mtlOutput.println("\tTr 1.000");
        mtlOutput.println("\tTf 1.000 1.000 1.000");
      }

      boolean materialTarget = (target_window == TypeWindow.HTML) || (target_window == TypeWindow.OBJ3D);
      if (materialTarget && this.displayTexture) {
        String old_Texture_path = this.Textures_path[n_Map];
        String the_filename = old_Texture_path.substring(old_Texture_path.lastIndexOf("/") + 1);
        String new_Texture_path = Folder_Export3D + "/" + Subfolder_exportMaps + the_filename;

        println("Copying texture:", old_Texture_path, ">", new_Texture_path);
        saveBytes(new_Texture_path, loadBytes(old_Texture_path));

        if (target_window == TypeWindow.OBJ3D) {
          mtlOutput.println("\tmap_Kd " + Subfolder_exportMaps + the_filename);
          mtlOutput.println("\tmap_d " + Subfolder_exportMaps + the_filename);
        }
        if (target_window == TypeWindow.HTML) {
          htmlOutput.println("\t\t\t\t\t<ImageTexture url='" + Subfolder_exportMaps + the_filename + "'><ImageTexture/>");
        }
      }

      if (target_window == TypeWindow.HTML) {
        htmlOutput.println("\t\t\t\t</Appearance>");
      }
    }
  }

  void beginLandGroup () {
    current_Material = User3D.creatorMaterial;
    current_Tessellation = User3D.creatorTessellation;
    current_Layer = User3D.creatorLayer;
    current_Visibility = User3D.creatorVisibility;
    current_Weight = User3D.creatorWeight;
    current_Closed = User3D.creatorClosed;

    allGroups.beginNewGroup(0, 0, 0, 1, 1, 1, 0, 0, 0);
  }

  void drawLandRow (int target_window, int i, int tessellation, int totalNumberOfSubs, int _turn, int PAL_type, int PAL_direction, float PAL_multiplier) {
    for (int j = 0; j < this.columnCount - 1; j++) {
      drawLandCell(target_window, i, j, tessellation, totalNumberOfSubs, _turn, PAL_type, PAL_direction, PAL_multiplier);
    }

    if ((target_window == TypeWindow.TerrainMesh) && (i == 0)) {
      closeLandCenterGap(i);
    }
  }

  // Creates a polygon around the center to close the gap left by skipStart.
  void closeLandCenterGap (int i) {
    int[] _face = new int[this.columnCount - 1];
    for (int j = 0; j < _face.length; j++) {
      _face[j] = allPoints.create(this.Mesh[i + 1][j][0], this.Mesh[i + 1][j][1], this.Mesh[i + 1][j][2]);
    }
    allFaces.create(_face);
  }

  void drawLandCell (int target_window, int i, int j, int tessellation, int totalNumberOfSubs, int _turn, int PAL_type, int PAL_direction, float PAL_multiplier) {
    float[][] base_Vertices = landCellBaseVertices(i, j);

    for (int n = 0; n < totalNumberOfSubs; n++) {
      float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);
      drawLandSubFace(target_window, subFace, i, _turn, PAL_type, PAL_direction, PAL_multiplier);
    }
  }

  void drawLandSubFace (int target_window, float[][] subFace, int i, int _turn, int PAL_type, int PAL_direction, float PAL_multiplier) {
    int n_Map = selectLandTextureMap(subFace);

    beginLandShape(target_window, subFace, n_Map, _turn);

    int[] newFace = new int[subFace.length]; // used only for target_window == RENDER
    for (int s = 0; s < subFace.length; s++) {
      renderLandVertex(target_window, subFace, newFace, s, i, _turn, n_Map, PAL_type, PAL_direction, PAL_multiplier);
    }

    endLandShape(target_window, i, n_Map, _turn);

    if ((target_window == TypeWindow.WIN3D) && shouldStrokeLandSubFace(n_Map)) {
      this.winEdgeBatch.add(projectLandSubFaceForWIN3D(subFace));
    }

    if (this.displayTexture && this.displayDepth) {
      writeLandDepthWalls(target_window, subFace, n_Map);
    }
  }

  // Reproduces, per subface, the exact stroke on/off rule the old
  // per-shape code applied: with texturing off, edges follow the global
  // allFaces.displayEdges toggle; with texturing on, a cell only gets an
  // outline when no texture tile actually covers it (n_Map == -1) - shown
  // as a visual placeholder for the gap - regardless of displayEdges.
  boolean shouldStrokeLandSubFace (int n_Map) {
    if (this.displayTexture) return (n_Map == -1);
    return allFaces.displayEdges;
  }

  // Projects a subface's raw coordinates into the same WIN3D screen-space
  // values passed to vertex() in renderLandVertexShaded()/
  // renderLandVertexTextured(), for later batched stroking.
  float[][] projectLandSubFaceForWIN3D (float[][] subFace) {
    float[][] poly = new float[subFace.length][3];
    for (int s = 0; s < subFace.length; s++) {
      poly[s][0] =  subFace[s][0] * overallScale * WIN3D.scale;
      poly[s][1] = -subFace[s][1] * overallScale * WIN3D.scale;
      poly[s][2] =  subFace[s][2] * overallScale * WIN3D.scale;
    }
    return poly;
  }

  // Strokes every subface outline recorded above in one beginShape(LINES)
  // pass - they all share the exact same black, weight-1 stroke, so
  // there's nothing per-cell lost by batching them.
  void flushLandEdgeBatch () {
    if ((this.winEdgeBatch == null) || (this.winEdgeBatch.size() == 0)) {
      this.winEdgeBatch = null;
      return;
    }

    WIN3D.graphics.noFill();
    WIN3D.graphics.strokeWeight(1);
    WIN3D.graphics.stroke(0, 0, 0);
    WIN3D.graphics.beginShape(LINES);

    for (int p = 0; p < this.winEdgeBatch.size(); p++) {
      float[][] poly = this.winEdgeBatch.get(p);
      int n = poly.length;

      for (int s = 0; s < n; s++) {
        int s_next = (s + 1) % n;
        WIN3D.graphics.vertex(poly[s][0], poly[s][1], poly[s][2]);
        WIN3D.graphics.vertex(poly[s_next][0], poly[s_next][1], poly[s_next][2]);
      }
    }

    WIN3D.graphics.endShape();
    this.winEdgeBatch = null;
  }

  // x, y are a vertex's local mesh coordinates (meters, relative to the
  // CURRENT station). Textures_offsetX/Y[n_Map] is where that texture's own
  // capture center now sits in that same local frame (see
  // recomputeTextureOffsets()) - subtracting it re-centers the lookup on the
  // texture's true position instead of assuming it's still at the origin,
  // which is what lets a re-centered station reuse a previously-downloaded,
  // off-center texture by panning it across the mesh.
  float landTextureU (float x, int n_Map) {
    return ((x - this.Textures_offsetX[n_Map]) / this.Textures_horizontalUnitScale[n_Map] + 0.5);
  }

  float landTextureV (float y, int n_Map) {
    return ((this.Textures_offsetY[n_Map] - y) / this.Textures_verticalUnitScale[n_Map] + 0.5);
  }

  int selectLandTextureMap (float[][] subFace) {
    if (!this.displayTexture) return -1;

    int n_Map = -1;
    for (int q = 0; q < this.Textures_num; q++) { // increase resolution until every corner fits inside a map
      n_Map = q;
      for (int s = 0; s < subFace.length; s++) {
        float u = landTextureU(subFace[s][0], q);
        float v = landTextureV(subFace[s][1], q);
        if ((0.05 > u) || (u > 0.95) || (0.05 > v) || (v > 0.95)) { // exclude margins where the legend is printed
          n_Map = -1;
          break;
        }
      }
      if (n_Map == q) break;
    }
    return n_Map;
  }

  void beginLandShape (int target_window, float[][] subFace, int n_Map, int _turn) {
    if (target_window == TypeWindow.SKY2D) {
      SKY2D_graphics.beginShape();
      SKY2D_graphics.fill(255);
      SKY2D_graphics.noStroke();
    }

    if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.beginShape();
      WIN3D.graphics.noStroke();

      if (this.displayTexture) {
        if (n_Map != -1) {
          WIN3D.graphics.texture(this.Textures_map[n_Map]);
        } else {
          WIN3D.graphics.noFill();
        }
      }

      if (this.win3DCache_rebuilding) {
        if (this.displayTexture && (n_Map == -1)) {
          this.win3DCache_currentChunk = null; // invisible gap cell - its outline is cached separately via winEdgeBatch
        } else {
          this.win3DCache_currentChunk = this.win3DCache_getQuadChunk(n_Map);
        }
      }
    }

    if ((target_window == TypeWindow.OBJ3D) && (_turn == 3) && this.displayTexture && User3D.exporterMaterialLibrary && (n_Map != -1)) {
      objOutput.println("usemtl TerrainMap" + nf(n_Map, 0));
    }

    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t<shape>");
      if (n_Map != -1) {
        htmlOutput.println("\t\t\t\t\t<Appearance USE='TerrainMap" + nf(n_Map, 0) + "'></Appearance>");
      }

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
        htmlOutput.print(nf(subFace[s][0], 0, User3D.exporterPrecisionVertex) + " " +
                          nf(subFace[s][1], 0, User3D.exporterPrecisionVertex) + " " +
                          nf(subFace[s][2], 0, User3D.exporterPrecisionVertex));
      }
      htmlOutput.println("'></Coordinate>");
    }
  }

  void renderLandVertex (int target_window, float[][] subFace, int[] newFace, int s, int i, int _turn, int n_Map, int PAL_type, int PAL_direction, float PAL_multiplier) {
    if ((target_window == TypeWindow.RENDER) && (i < 5)) { // don't add points farther away
      newFace[s] = entirePointsX.size();
      entirePointsX.add(subFace[s][0]);
      entirePointsY.add(subFace[s][1]);
      entirePointsZ.add(subFace[s][2]);
      if (s == subFace.length - 1) entireFaces.add(newFace);
    }

    if (target_window == TypeWindow.SKY2D) {
      SKY2D_graphics.vertex(subFace[s][0], -subFace[s][1], subFace[s][2]);
    }

    if ((target_window == TypeWindow.TerrainMesh) && (i != 0)) { // avoid duplicate points at the center
      allPoints.create(subFace[s][0], subFace[s][1], subFace[s][2]);
    }

    if (!this.displayTexture) {
      renderLandVertexShaded(target_window, subFace, s, PAL_type, PAL_direction, PAL_multiplier);
    } else {
      renderLandVertexTextured(target_window, subFace, s, i, _turn, n_Map);
    }
  }

  void renderLandVertexShaded (int target_window, float[][] subFace, int s, int PAL_type, int PAL_direction, float PAL_multiplier) {
    if (WIN3D.shadingMode != SHADE.Surface_Wire) {
      float[] COL = { 255, 255, 255, 255 };
      int s_next = (s + 1) % subFace.length;
      int s_prev = (s + subFace.length - 1) % subFace.length;

      if (WIN3D.shadingMode == SHADE.Global_Solar) COL = SHADE.vertexRender_Global_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
      if (WIN3D.shadingMode == SHADE.Vertex_Solar) COL = SHADE.vertexRender_Vertex_Solar(subFace[s], subFace[s_prev], subFace[s_next], PAL_type, PAL_direction, PAL_multiplier);
      if (WIN3D.shadingMode == SHADE.Vertex_Solid) COL = SHADE.vertexRender_Vertex_Solid(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
      if (WIN3D.shadingMode == SHADE.Vertex_Elevation) COL = SHADE.vertexRender_Vertex_Elevation(subFace[s], PAL_type, PAL_direction, PAL_multiplier);
      if (WIN3D.shadingMode == SHADE.Surface_White) COL = SHADE.vertexRender_Surface_White(255);
      if (WIN3D.shadingMode == SHADE.Surface_Materials) COL = SHADE.vertexRender_Surface_White(223);

      if (target_window == TypeWindow.WIN3D) {
        WIN3D.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
        if (this.win3DCache_rebuilding) this.win3DCache_currentChunk.fill(COL[1], COL[2], COL[3], COL[0]);
      }
    } else if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.noFill();
      if (this.win3DCache_rebuilding) this.win3DCache_currentChunk.noFill();
    }

    if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, subFace[s][2] * overallScale * WIN3D.scale);
      if (this.win3DCache_rebuilding) this.win3DCache_currentChunk.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, subFace[s][2] * overallScale * WIN3D.scale);
    }
  }

  void renderLandVertexTextured (int target_window, float[][] subFace, int s, int i, int _turn, int n_Map) {
    float u = 0;
    float v = 0;
    if (n_Map != -1) {
      u = landTextureU(subFace[s][0], n_Map);
      v = landTextureV(subFace[s][1], n_Map);
    }

    if (target_window == TypeWindow.WIN3D) {
      if (n_Map != -1) {
        WIN3D.graphics.vertex(
          subFace[s][0] * overallScale * WIN3D.scale,
          -subFace[s][1] * overallScale * WIN3D.scale,
          subFace[s][2] * overallScale * WIN3D.scale,
          u * this.Textures_map[n_Map].width,
          v * this.Textures_map[n_Map].height
        );
        if (this.win3DCache_rebuilding && (this.win3DCache_currentChunk != null)) {
          this.win3DCache_currentChunk.vertex(
            subFace[s][0] * overallScale * WIN3D.scale,
            -subFace[s][1] * overallScale * WIN3D.scale,
            subFace[s][2] * overallScale * WIN3D.scale,
            u * this.Textures_map[n_Map].width,
            v * this.Textures_map[n_Map].height
          );
        }
      } else {
        WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, subFace[s][2] * overallScale * WIN3D.scale);
        // win3DCache_currentChunk is null here (see beginLandShape()) - this
        // gap cell is intentionally not cached, it's fully invisible anyway.
      }
    }

    if (target_window == TypeWindow.OBJ3D) {
      if (_turn == 1) OBJprintVertex(subFace[s][0], subFace[s][1], subFace[s][2]);
      if (_turn == 2) {
        v = 1 - v; // mirroring the image
        OBJprintVtexture(u, v, 0);
      }
      if (_turn == 3) num_vertices_added += 1;
    }

    if ((target_window == TypeWindow.HTML) && (n_Map != -1)) {
      if (s == 0) htmlOutput.print("\t\t\t\t\t\t<TextureCoordinate point='");
      if (s > 0) htmlOutput.print(",");
      v = 1 - v; // mirroring the image
      HTMLprintVtexture(u, v);
      if (s == subFace.length - 1) htmlOutput.println("'></TextureCoordinate>");
    }
  }

  void endLandShape (int target_window, int i, int n_Map, int _turn) {
    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t\t</IndexedFaceSet>");
      htmlOutput.println("\t\t\t\t</shape>");
    }

    if (target_window == TypeWindow.SKY2D) {
      SKY2D_graphics.endShape(CLOSE);
    }

    if (target_window == TypeWindow.WIN3D) {
      WIN3D.graphics.endShape(CLOSE);
    }

    if ((target_window == TypeWindow.OBJ3D) && (_turn == 3) && this.displayTexture) {
      writeTerrainObjFace();
    }

    if ((target_window == TypeWindow.TerrainMesh) && (i != 0)) { // avoid duplicate points at the center
      int len = allPoints.getLength();
      allFaces.create(new int[] { len - 4, len - 3, len - 2, len - 1 });
    }
  }

  void writeTerrainObjFace () {
    String n1_txt = nf(obj_lastVertexNumber + num_vertices_added - 3, 0);
    String n2_txt = nf(obj_lastVertexNumber + num_vertices_added - 2, 0);
    String n3_txt = nf(obj_lastVertexNumber + num_vertices_added - 1, 0);
    String n4_txt = nf(obj_lastVertexNumber + num_vertices_added - 0, 0);

    String m1_txt = nf(obj_lastVtextureNumber + num_vertices_added - 3, 0);
    String m2_txt = nf(obj_lastVtextureNumber + num_vertices_added - 2, 0);
    String m3_txt = nf(obj_lastVtextureNumber + num_vertices_added - 1, 0);
    String m4_txt = nf(obj_lastVtextureNumber + num_vertices_added - 0, 0);

    obj_lastFaceNumber += 1;
    objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n2_txt + "/" + m2_txt + " " + n3_txt + "/" + m3_txt + " " + n4_txt + "/" + m4_txt);

    if (User3D.exporterDoubleSided) {
      obj_lastFaceNumber += 1;
      objOutput.println("f " + n1_txt + "/" + m1_txt + " " + n4_txt + "/" + m4_txt + " " + n3_txt + "/" + m3_txt + " " + n2_txt + "/" + m2_txt);
    }
  }

  void writeLandDepthWalls (int target_window, float[][] subFace, int n_Map) {
    if (target_window != TypeWindow.WIN3D) return;
    WIN3D.graphics.fill(223, 223, 223);
    WIN3D.graphics.noStroke();

    for (int s = 0; s < subFace.length; s++) {
      int s_next = (s + 1) % subFace.length;

      float u = 0;
      float v = 0;
      float u_next = 0;
      float v_next = 0;
      if (n_Map != -1) {
        u = landTextureU(subFace[s][0], n_Map);
        v = landTextureV(subFace[s][1], n_Map);

        u_next = landTextureU(subFace[s_next][0], n_Map);
        v_next = landTextureV(subFace[s_next][1], n_Map);
      }

      WIN3D.graphics.beginShape();
      if (n_Map != -1) {
        WIN3D.graphics.texture(this.Textures_map[n_Map]);
        WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, subFace[s][2] * overallScale * WIN3D.scale, u * this.Textures_map[n_Map].width, v * this.Textures_map[n_Map].height);
        WIN3D.graphics.vertex(subFace[s_next][0] * overallScale * WIN3D.scale, -subFace[s_next][1] * overallScale * WIN3D.scale, subFace[s_next][2] * overallScale * WIN3D.scale, u_next * this.Textures_map[n_Map].width, v_next * this.Textures_map[n_Map].height);
        WIN3D.graphics.vertex(subFace[s_next][0] * overallScale * WIN3D.scale, -subFace[s_next][1] * overallScale * WIN3D.scale, (subFace[s_next][2] - CrustDepth) * overallScale * WIN3D.scale, u_next * this.Textures_map[n_Map].width, v_next * this.Textures_map[n_Map].height);
        WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, (subFace[s][2] - CrustDepth) * overallScale * WIN3D.scale, u * this.Textures_map[n_Map].width, v * this.Textures_map[n_Map].height);
      } else {
        WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, subFace[s][2] * overallScale * WIN3D.scale);
        WIN3D.graphics.vertex(subFace[s_next][0] * overallScale * WIN3D.scale, -subFace[s_next][1] * overallScale * WIN3D.scale, subFace[s_next][2] * overallScale * WIN3D.scale);
        WIN3D.graphics.vertex(subFace[s_next][0] * overallScale * WIN3D.scale, -subFace[s_next][1] * overallScale * WIN3D.scale, (subFace[s_next][2] - CrustDepth) * overallScale * WIN3D.scale);
        WIN3D.graphics.vertex(subFace[s][0] * overallScale * WIN3D.scale, -subFace[s][1] * overallScale * WIN3D.scale, (subFace[s][2] - CrustDepth) * overallScale * WIN3D.scale);
      }
      WIN3D.graphics.endShape(CLOSE);
    }
  }

  void drawTerrainVertices () {
    if (!this.displayPoints) return;

    WIN3D.graphics.fill(191, 191, 0);
    WIN3D.graphics.noStroke();
    WIN3D.graphics.sphereDetail(6, 4);

    for (int i = 0; i < this.rowCount; i++) {
      for (int j = 0; j < this.columnCount; j++) {
        float x = this.Mesh[i][j][0];
        float y = this.Mesh[i][j][1];
        float z = this.Mesh[i][j][2];
        float R = 2.0 * overallScale;

        WIN3D.graphics.pushMatrix();
        WIN3D.graphics.translate(x * overallScale * WIN3D.scale, -y * overallScale * WIN3D.scale, z * overallScale * WIN3D.scale);
        WIN3D.graphics.sphere(R);
        WIN3D.graphics.popMatrix();
      }
    }
  }

  void castShadows () {
    if (!this.displaySurface) return;

    int tessellation = this.displayTessellation;

    int totalNumberOfSubs = 1;
    if (tessellation > 0) totalNumberOfSubs = 4 * int(funcs.roundTo(pow(4, tessellation - 1), 1)); // x4: a LAND cell has 4 points

    for (int Li = this.skipStart; Li < this.rowCount - 1 - this.skipEnd; Li++) {
      for (int Lj = 0; Lj < this.columnCount - 1; Lj++) {
        float[][] base_Vertices = landCellBaseVertices(Li, Lj);

        for (int n = 0; n < totalNumberOfSubs; n++) {
          float[][] subFace = funcs.getSubFace(base_Vertices, tessellation, n);
          castLandSubFaceShadow(subFace);
        }
      }
    }
  }

  void castLandSubFaceShadow (float[][] subFace) {
    // Every section stores X/Y/Z as a plain WORLD position added AFTER
    // rotation (sections.pde) - see faces.pde's own castShadows() for
    // the identical conversion.
    float depthOffset = arbitrarySection_rotateWorldToLocal(allSolarImpacts.X, allSolarImpacts.Y, allSolarImpacts.Z, allSolarImpacts.rotX, allSolarImpacts.rotY, allSolarImpacts.rotZ)[2];

    for (int s = 0; s < subFace.length; s++) {
      // Every section is the same arbitrary-orientation shape now -
      // always rotate into its local frame (arbitrarySection.pde).
      float[] local = arbitrarySection_rotateWorldToLocal(subFace[s][0], subFace[s][1], subFace[s][2], allSolarImpacts.rotX, allSolarImpacts.rotY, allSolarImpacts.rotZ);

      subFace[s][0] = local[0];
      subFace[s][1] = local[1];
      subFace[s][2] = local[2];
    }

    SHADOW_graphics.beginShape();

    for (int s = 0; s < subFace.length; s++) {
      float z = subFace[s][2] - depthOffset;
      float x = subFace[s][0] - z * SunR_Rotated[1] / SunR_Rotated[3];
      float y = subFace[s][1] - z * SunR_Rotated[2] / SunR_Rotated[3];

      if (z >= 0) {
        // x/y are already in the same local frame Shades_offsetX/Y is
        // (both rotated above/in castShadowsCurrentSection.pde), so no
        // further rotation is needed here.
        SHADOW_graphics.vertex((x - Shades_offsetX) * Shades_scaleX, -((y - Shades_offsetY) * Shades_scaleY));
      } else {
        castLandShadowClippedEdge(subFace, s, (s + subFace.length - 1) % subFace.length, x, y, z, depthOffset);
        castLandShadowClippedEdge(subFace, s, (s + 1) % subFace.length, x, y, z, depthOffset);
      }
    }

    SHADOW_graphics.endShape(CLOSE);
  }

  // When the current vertex is below the horizon (z < 0) but its neighbor is above it,
  // clip the shadow edge at the horizon and emit that clipped point instead.
  void castLandShadowClippedEdge (float[][] subFace, int s, int s_neighbor, float x, float y, float z, float depthOffset) {
    float z_n = subFace[s_neighbor][2] - depthOffset;
    float x_n = subFace[s_neighbor][0] - z_n * SunR_Rotated[1] / SunR_Rotated[3];
    float y_n = subFace[s_neighbor][1] - z_n * SunR_Rotated[2] / SunR_Rotated[3];

    if (z_n <= 0) return;

    float ratio = z_n / (z_n - z);
    float x_trim = x_n * (1 - ratio) + x * ratio;
    float y_trim = y_n * (1 - ratio) + y * ratio;

    SHADOW_graphics.vertex((x_trim - Shades_offsetX) * Shades_scaleX, -((y_trim - Shades_offsetY) * Shades_scaleY));
  }


  float[] intersect (float[] ray_pnt, float[] ray_dir) {
    int numCells = (this.rowCount - 1) * (this.columnCount - 1);
    float[] best = { -1, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined };
    float pre_dist = FLOAT_undefined;

    for (int f = 0; f < numCells; f++) {
      float[] hit = intersectLandCell(f, ray_pnt, ray_dir); // {X, Y, Z, dist}, dist == FLOAT_undefined if no hit
      if (pre_dist > hit[3]) {
        pre_dist = hit[3];
        best[0] = f;
        best[1] = hit[0];
        best[2] = hit[1];
        best[3] = hit[2];
        best[4] = hit[3];
      }
    }

    return best;
  }

  // The LAND cell is tested as 4 triangles fanned around its centroid G.
  float[] intersectLandCell (int f, float[] ray_pnt, float[] ray_dir) {
    float[] miss = { FLOAT_undefined, FLOAT_undefined, FLOAT_undefined, FLOAT_undefined };

    int LAND_i = f / (this.columnCount - 1);
    int LAND_j = f % (this.columnCount - 1);

    float[] A = this.Mesh[LAND_i][LAND_j];
    float[] B = this.Mesh[LAND_i][LAND_j + 1];
    float[] C = this.Mesh[LAND_i + 1][LAND_j + 1];
    float[] D = this.Mesh[LAND_i + 1][LAND_j];
    float[] G = { 0.25 * (A[0] + B[0] + C[0] + D[0]), 0.25 * (A[1] + B[1] + C[1] + D[1]), 0.25 * (A[2] + B[2] + C[2] + D[2]) };

    float X_intersect = FLOAT_undefined;
    float Y_intersect = FLOAT_undefined;
    float Z_intersect = FLOAT_undefined;
    float dist2intersect = FLOAT_undefined;
    boolean InPoly = false;

    for (int i = 0; (i < 4) && !InPoly; i++) {
      float[] M = (i == 0) ? A : (i == 1) ? B : (i == 2) ? C : D;
      float[] N = (i == 0) ? B : (i == 1) ? C : (i == 2) ? D : A;

      float[] NG = funcs.vec3_diff(N, G);
      float[] GM = funcs.vec3_diff(G, M);
      float[] face_norm = funcs.vec3_cross(NG, GM);
      float face_offset = ((G[0] + M[0] + N[0]) * face_norm[0] + (G[1] + M[1] + N[1]) * face_norm[1] + (G[2] + M[2] + N[2]) * face_norm[2]) / 3.0;

      float R = -funcs.vec3_dot(ray_dir, face_norm);
      if ((R < FLOAT_tiny) && (R > -FLOAT_tiny)) continue; // ray parallel to this triangle's plane

      dist2intersect = (funcs.vec3_dot(ray_pnt, face_norm) - face_offset) / R;
      if (dist2intersect <= FLOAT_tiny) continue;

      X_intersect = dist2intersect * ray_dir[0] + ray_pnt[0];
      Y_intersect = dist2intersect * ray_dir[1] + ray_pnt[1];
      Z_intersect = dist2intersect * ray_dir[2] + ray_pnt[2];
      float[] P = { X_intersect, Y_intersect, Z_intersect };

      InPoly = funcs.isInside_Triangle(P, M, N, G);
    }

    if (!InPoly) return miss;
    return new float[] { X_intersect, Y_intersect, Z_intersect, dist2intersect };
  }


  // copyTexturesAlongside controls the one part of this method that
  // isn't pure serialization: when true, it copies every terrain
  // texture file into a Textures/ subfolder next to the file being
  // written (so the saved project is portable - move the .xml folder
  // and its terrain textures travel with it) and rewrites
  // this.Textures_path[] in place to point at the copied location. That
  // belongs in an actual file Save (and Hold, which is also a real
  // file), but not in an in-memory-only snapshot - see undoRedo.pde's
  // own notes on why. The no-arg overload below is every pre-existing
  // caller's default (true), unchanged.
  public void to_XML (XML xml) {
    this.to_XML(xml, true);
  }

  public void to_XML (XML xml, boolean copyTexturesAlongside) {    {
      XML parent = xml.addChild(this.CLASS_STAMP);

      XML_setInt(parent, "displayTessellation", this.displayTessellation);
      XML_setBoolean(parent, "loadTexture", this.loadTexture);
      XML_setBoolean(parent, "loadMesh", this.loadMesh);
      XML_setBoolean(parent, "displaySurface", this.displaySurface);
      XML_setBoolean(parent, "displayPoints", this.displayPoints);
      XML_setBoolean(parent, "displayTexture", this.displayTexture);
      XML_setBoolean(parent, "displayDepth", this.displayDepth);
      XML_setInt(parent, "colorScaleIndex", this.colorScaleIndex);
      XML_setInt(parent, "colorScaleDirection", this.colorScaleDirection);
      XML_setFloat(parent, "colorScaleFactor", this.colorScaleFactor);
      XML_setInt(parent, "skipStart", this.skipStart);
      XML_setInt(parent, "skipEnd", this.skipEnd);
      XML_setInt(parent, "rowCount", this.rowCount);
      XML_setInt(parent, "columnCount", this.columnCount);

      // this.Mesh is lazily built by update_mesh()/build_flat_mesh()
      // (both further up this file), normally driven by updateStation()
      // during the app's own startup sequence - never by this class's
      // own constructor. A bare `new solarchvision_bim()` that skips
      // that startup sequence entirely (every JUnit test's own harness,
      // ScheduleTest's seedScene3DHistory()/buildScene3DSnapshot() path
      // included) never populates it, so it's still null here - write
      // zero <item> children rather than NPEing on this.Mesh.length;
      // from_XML() below already tolerates zero items fine (it just
      // ends up with a rowCount x columnCount array of untouched 0s,
      // same as any other "no terrain data yet" state).
      if (this.Mesh != null) {
        int vNo = 0;
        for (int i = 0; i < this.Mesh.length; i++) {
          for (int j = 0; j < this.Mesh[i].length; j++) {
            XML child = parent.addChild("item");
            XML_setInt(child, "id", vNo);
            String txt = "";
            for (int k = 0; k < 3; k++) { // x, y, z
              txt += nf(this.Mesh[i][j][k], 0, 4).replace(",", ".");
              if (k < this.Mesh[i][j].length - 1) txt += ",";
            }
            XML_setContent(child, txt);
            vNo += 1;
          }
        }
      }
    }

    {
      if (copyTexturesAlongside) {
        String the_dir = save_folder;

        for (int q = 0; q < this.Textures_num; q++) {
          int n_Map = q;
          int lastSlash = this.Textures_path[n_Map].lastIndexOf("/");
          String the_filename = this.Textures_path[n_Map].substring(lastSlash + 1);
          String sourceFolderPath = this.Textures_path[n_Map].substring(0, lastSlash);
          String sourceFolderName = sourceFolderPath.substring(sourceFolderPath.lastIndexOf("/") + 1);
          // Prefix the source lat/lon folder name so two different station
          // positions' same-named ELEV_<width>.jpg files don't collide once
          // flattened into one Textures/ folder.
          String fileLocation = "Textures/" + sourceFolderName + "_" + the_filename;
          String new_Texture_path = the_dir + "/" + fileLocation;

          if (!this.Textures_path[n_Map].toUpperCase().equals(new_Texture_path.toUpperCase())) {
            println("Copying texture:", this.Textures_path[n_Map], ">", new_Texture_path);
            saveBytes(new_Texture_path, loadBytes(this.Textures_path[n_Map]));
            this.Textures_path[n_Map] = fileLocation;
          }
        }
      }

      XML parent = xml.addChild(this.CLASS_STAMP + "Texture");
      XML_setInt(parent, "ni", this.Textures_num);

      for (int i = 0; i < this.Textures_num; i++) {
        XML child = parent.addChild("item");
        XML_setInt(child, "id", i);
        XML_setFloat(child, "horizontalUnitScale", this.Textures_horizontalUnitScale[i]);
        XML_setFloat(child, "verticalUnitScale", this.Textures_verticalUnitScale[i]);
        XML_setLatLon(child, "centerLat", this.Textures_centerLat[i]);
        XML_setLatLon(child, "centerLon", this.Textures_centerLon[i]);
        XML_setContent(child, this.Textures_path[i]);
      }
    }
  }

  public void from_XML (XML xml) {    {
      XML parent = xml.getChild(this.CLASS_STAMP);

      this.displayTessellation = XML_getInt(parent, "displayTessellation");
      this.loadTexture = XML_getBoolean(parent, "loadTexture");
      this.loadMesh = XML_getBoolean(parent, "loadMesh");
      this.displaySurface = XML_getBoolean(parent, "displaySurface");
      this.displayPoints = XML_getBoolean(parent, "displayPoints");
      this.displayTexture = XML_getBoolean(parent, "displayTexture");
      this.displayDepth = XML_getBoolean(parent, "displayDepth");
      this.colorScaleIndex = XML_getInt(parent, "colorScaleIndex");
      this.colorScaleDirection = XML_getInt(parent, "colorScaleDirection");
      this.colorScaleFactor = XML_getFloat(parent, "colorScaleFactor");
      this.skipStart = XML_getInt(parent, "skipStart");
      this.skipEnd = XML_getInt(parent, "skipEnd");
      this.rowCount = XML_getInt(parent, "rowCount");
      this.columnCount = XML_getInt(parent, "columnCount");

      this.Mesh = new float[this.rowCount][this.columnCount][3];

      // Bounded by children.length, not always rowCount*columnCount -
      // to_XML() above writes zero <item> children whenever this.Mesh
      // was still null (lazily built by update_mesh()/build_flat_mesh(),
      // never by this class's own constructor) at snapshot time, same
      // "nothing to restore yet" state this.Mesh just ends up staying
      // in (freshly allocated above, untouched 0s) rather than this
      // loop reaching for a children[i] that was never written.
      XML[] children = parent.getChildren("item");
      int itemCount = min(children.length, this.rowCount * this.columnCount);
      for (int i = 0; i < itemCount; i++) {
        String txt = XML_getContent(children[i]);
        String[] parts = split(txt, ",");
        for (int j = 0; j < parts.length; j++) {
          this.Mesh[(i / this.columnCount)][(i % this.columnCount)][j] = float(parts[j]);
        }
      }
    }

    {
      XML parent = xml.getChild(this.CLASS_STAMP + "Texture");

      int pre_Terrain_Textures_num = this.Textures_num;
      this.Textures_num = XML_getInt(parent, "ni");

      if (pre_Terrain_Textures_num != this.Textures_num) {
        int ni = this.Textures_num;
        this.Textures_path = new String[ni];
        this.Textures_map = new PImage[ni];
        for (int i = 0; i < this.Textures_num; i++) {
          this.Textures_path[i] = "";
          this.Textures_map[i] = createImage(2, 2, RGB); // empty and small
        }
      }

      XML[] children = parent.getChildren("item");
      this.Textures_horizontalUnitScale = new float [this.Textures_num];
      this.Textures_verticalUnitScale = new float [this.Textures_num];
      this.Textures_centerLat = new float [this.Textures_num];
      this.Textures_centerLon = new float [this.Textures_num];
      for (int i = 0; i < this.Textures_num; i++) {
        this.Textures_horizontalUnitScale[i] = children[i].getFloat("horizontalUnitScale");
        this.Textures_verticalUnitScale[i] = children[i].getFloat("verticalUnitScale");

        this.Textures_centerLat[i] = children[i].getFloat("centerLat");
        this.Textures_centerLon[i] = children[i].getFloat("centerLon");

        String new_Texture_path = XML_getContent(children[i]);

        if (!this.Textures_path[i].toUpperCase().equals(new_Texture_path.toUpperCase())) {
          this.Textures_path[i] = new_Texture_path;

          if (!this.Textures_path[i].equals("")) {
            println("Loading texture:", this.Textures_path[i]);
            PImage loaded = loadImage(Folder_Project + "/" + this.Textures_path[i]);
            if (loaded != null) this.Textures_map[i] = loaded;
          }
        }
      }

      this.recomputeTextureOffsets();
    }
  }
}

class Tropo3D {

  final static String CLASS_STAMP = "tropo3D";

  final static float LONGITUDE_SPAN = 360.0;
  final static float LATITUDE_SPAN  = 180.0;
  final static float BOUNDARY_SCALE = 0.001; // filenames encode boundaries in millidegrees

  float parameterAltitude = 2000; // put clouds at 2Km

  final static int   TROPO_DOWNLOAD_WIDTH  = 1800;
  final static int   TROPO_DOWNLOAD_HEIGHT = 900;
  final static float TROPO_BOUNDARY_HALF_SPAN = 1.5;

  float lat_step = 1; //in degrees
  float lon_step  = 1; //in degrees

  // Which of the TROPO_timeSteps (24, one per hour) cached slots
  // (Filenames/Map/BoundariesX/BoundariesY) is currently shown - synced
  // with SHADE_HOUR_ANGLE (the same hour ShadeViewport()/sun3D.pde/
  // moon3D.pde already track, and what Alt+Left/Right, Space/Backspace
  // and 't'/'T' (viewport3D.pde's own handleCommandKey()) all step through
  // "Shade Next/Previous Hour", actions.pde) rather than its own
  // independently-advanced counter, so the troposphere layer always
  // reflects whatever hour the rest of the live view is already showing,
  // with nothing to keep in sync by hand. % TROPO_timeSteps wraps
  // SHADE_HOUR_ANGLE's own [SHADE_FIRST_HOUR, SHADE_LAST_HOUR] = [0, 24]
  // range (see those fields' own comments) down into this array's valid
  // [0, 23] index range - SHADE_HOUR_ANGLE is never negative, so plain %
  // (not Java's general floor-mod workaround) is enough here.
  int i_Map () {
    return SHADE_HOUR_ANGLE % TROPO_timeSteps;
  }

  boolean displaySurface = false;
  boolean displayTexture = true;

  String[] Filenames;
  PImage[] Map;
  float[][] BoundariesX;
  float[][] BoundariesY;

  class FaceVertex {
    float x, y, z;
    float u, v;
    float lat, lon;
  }

  class DateTimeUTC {
    int year, month, day, hour;
  }

  void resize_images () {
    this.Filenames  = new String[TROPO_timeSteps];
    this.Map        = new PImage[TROPO_timeSteps];
    this.BoundariesX = new float[TROPO_timeSteps][2];
    this.BoundariesY = new float[TROPO_timeSteps][2];

    for (int i = 0; i < TROPO_timeSteps; i++) {
      resetSlot(i);
    }
  }

  void resetSlot (int i) {
    this.Filenames[i] = "";
    this.Map[i] = createImage(2, 2, RGB); // empty and small
    this.BoundariesX[i][0] = 0;
    this.BoundariesX[i][1] = 0;
    this.BoundariesY[i][0] = 0;
    this.BoundariesY[i][1] = 0;
  }

  void load_images () {
    String[] allFilenames = sort(OPESYS.getFiles(Folder_GEOMET));
    int LocationTimeZone = getLocationTimeZone();

    DateTimeUTC dt = currentUTC();

    for (int i = 0; i < TROPO_timeSteps; i++) {
      advanceHourForward(dt);
      String targetHourLabel = nf((dt.hour + LocationTimeZone) % 24, 2);
      loadSlotIfMatch(i, allFilenames, targetHourLabel);
    }

    view_changed();
  }

  DateTimeUTC currentUTC () {
    int[] rightNow = getNow_inUTC();
    DateTimeUTC dt = new DateTimeUTC();
    dt.year  = rightNow[0];
    dt.month = rightNow[1];
    dt.day   = rightNow[2];
    dt.hour  = rightNow[3];
    return dt;
  }

  void advanceHourForward (DateTimeUTC dt) {
    dt.hour += 1;
    if (dt.hour > 23) {
      dt.hour -= 24;
      dt.day += 1;
      if (dt.day > TIME.lengthOfMonths[dt.month - 1]) {
        dt.day = 1;
        dt.month += 1;
        if (dt.month > 12) {
          dt.month = 1;
          dt.year += 1;
        }
      }
    }
  }

  void advanceHourBackward (DateTimeUTC dt) {
    dt.hour -= 1;
    if (dt.hour < 0) {
      dt.hour += 24;
      dt.day -= 1;
      // Valid days are 1..lengthOfMonths[month-1] (see time.pde), so day
      // rolling over means it reaching 0, not dropping below 0 - matches
      // advanceHourForward()'s own "day > lengthOfMonths[month-1]" check
      // on the way up, one end of the same range. The same off-by-one
      // applied to month below (1..12, so 0 - not below it - is what
      // means "rolled past January"): confirmed by hand that the
      // original "< 0" checks leave day/month sitting at the otherwise-
      // unreachable value 0 - invalid on their own, and, for month
      // specifically, a TIME.lengthOfMonths[month - 1] = [-1] a few lines
      // down, which further calls into this function from that state
      // would throw on.
      if (dt.day < 1) {
        dt.month -= 1;
        if (dt.month < 1) {
          dt.month = 12;
          dt.year -= 1;
        }
        dt.day = TIME.lengthOfMonths[dt.month - 1];
      }
    }
  }

  void loadSlotIfMatch (int i, String[] allFilenames, String targetHourLabel) {
    for (int q = 0; q < allFilenames.length; q++) {
      String[] Parts = split(allFilenames[q], '_');
      if (Parts[0].equals(targetHourLabel)) {
        this.Filenames[i] = allFilenames[q];
        this.BoundariesX[i][0] = -float(Parts[1]) * BOUNDARY_SCALE;
        this.BoundariesY[i][0] =  float(Parts[2]) * BOUNDARY_SCALE;
        this.BoundariesX[i][1] = -float(Parts[3]) * BOUNDARY_SCALE;
        this.BoundariesY[i][1] =  float(Parts[4]) * BOUNDARY_SCALE;

        //println("\nLoading:", Folder_GEOMET + "/" + this.Filenames[i]);
        this.Map[i] = loadImage(Folder_GEOMET + "/" + this.Filenames[i]);
        return;
      }
    }
  }

  void download_images () {
    showWaitCursor();

    println("\nLoading Troposphere. Please wait...");

    int LocationTimeZone = getLocationTimeZone();
    DateTimeUTC dt = currentUTC();

    // Same console-bar/ProgressWindow shape as import_objects_OBJ()'s own
    // (importObj.pde, showImportProgress) - a plain single-threaded loop,
    // here over TROPO_timeSteps (24) network downloads instead of file
    // lines/entities, on the calling thread, so the only way to show
    // progress during it is this same manual throttle-and-paint trick.
    ProgressWindow tropoProgressWindow = (showTropoDownloadProgress && canShowProgressWindow()) ? new ProgressWindow("\nLoading Troposphere") : null;
    if (tropoProgressWindow != null) tropoProgressWindow.setVisible(true);

    float printed_Progress = 0;
    boolean aborted = false;

    try {
      for (int i = 0; i < TROPO_timeSteps; i++) {
        // Esc, caught by tropoProgressWindow's own Toolkit-level listener
        // (progressWindow.pde) regardless of which window has focus -
        // checked before this iteration's own network request, not
        // after.
        if ((tropoProgressWindow != null) && tropoProgressWindow.abortRequested) {
          echoAbortProgress();
          aborted = true;
          break;
        }

        if (WMS_type == DataType.SATELLITE_GOES) {
          advanceHourBackward(dt);
        } else {
          advanceHourForward(dt);
        }

        if (control != USER_AUTO) {
          float Progress = 100 * i / float(TROPO_timeSteps);
          int delta = (int) floor(Progress - printed_Progress);
          if (delta >= 1) {
            printProgressBarChunk(delta);
            printed_Progress = floor(Progress);
            if (tropoProgressWindow != null) tropoProgressWindow.updateFraction(Progress / 100.0f);
          }
        }

        String parameterStamp = buildParameterStamp();
        String domainStamp = buildDomainStamp();
        computeDownloadBoundaries(i);

        String link = buildRequestUrl(domainStamp, parameterStamp, dt, i);

        this.Map[i] = createImage(2, 2, RGB); // empty and small, until (if) the download succeeds

        String filename = buildLocalFilename(i, LocationTimeZone, dt);
        String target = Folder_GEOMET + "/" + filename;

        File dir = new File(target);
        if (!dir.isFile()) {
          boolean downloaded = tryDownload(target, link);
          if (downloaded) {
            if (parameterStamp.equals("_NT&STYLES=CLOUD")) {
              recolorCloudLayer(target);
            }
            if (WMS_type == DataType.SATELLITE_GOES) {
              recolorSatelliteVisibility(target);
            }
          }
        } else {
          println("\nAlready downloaded: " + target);
        }
      }
    } finally {
      if (tropoProgressWindow != null) tropoProgressWindow.dispose();
    }

    if (!aborted) {
      int remaining = (int) floor(100 - printed_Progress);
      printProgressBarChunk(remaining);
      println();
    }

    // Still loads whatever slots were actually downloaded before Esc -
    // same reasoning as every other abortable download here.
    this.load_images();

    if (!aborted) println("Troposphere loaded.");

    showArrowCursor();
  }

  String buildParameterStamp () {
    if (WMS_type == DataType.SATELLITE_GOES) {
      return "";
    }
    // Other WMS layers/styles available from the GeoMet service - kept here as a
    // reference menu for quickly swapping which layer gets downloaded. Only the
    // cloud-cover layer is currently active.
    //return "_GZ&STYLES=DEFAULT"; // Geopotential height (Value range mapping)
    //return "_UU&STYLES=WINDSPEED"; // Windspeed in knots
    //return "_UU&STYLES=WINDSPEEDKMH"; // Windspeed in km/h
    //return "_UU&STYLES=WINDARROWKMH"; // Wind arrows in km/h
    //return "_UU&STYLES=WINDARROW"; // Wind arrows in knots
    //return "_TT&STYLES=TEMPERATURE"; // Air temperature
    //return "_TT&STYLES=TEMPSUMMER"; // Air temperaturesummer range
    //return "_TT&STYLES=TEMPWINTER"; // Air temperaturewinter range
    //return "_ES&STYLES=DEWPOINTDEP"; // Dew point depression
    //return "_P0&STYLES=PRESSURE"; // Surface pressure
    //return "_PN&STYLES=PRESSURE4_LINE"; // Sea level pressure contour 4mb
    //return "_PN&STYLES=PRESSURE4"; // Sea level pressure 4mb
    //return "_PN&STYLES=PRESSURESEAHIGH"; // Sea level pressure high range
    //return "_PN&STYLES=PRESSURESEALOW"; // Sea level pressure low range
    //return "_PR&STYLES=PRECIPMM"; // Precipitations in millimeters
    //return "_PR&STYLES=CAPA24"; // Precipitations in millimeters (CaPA24)
    //return "_RT&STYLES=PRECIPRTMMH"; // Rate of precipitations in millimeters per hour
    //return "_RN&STYLES=PRECIPMM"; // Precipitations in millimeters
    //return "_FR&STYLES=PRECIPMM"; // Precipitations in millimeters
    //return "_SN&STYLES=PRECIPSNOW"; // Precipitations in centimeters
    //return "_I0&STYLES=TEMPSOIL"; // Soil Temperature
    //return "_I1&STYLES=WATERCONTENT"; // Water content
    //return "_I2&STYLES=ICECONTENT"; // Soil volumetric ice content
    //return "_I3&STYLES=WATERRETAINED"; // Water retained on the vegetation
    //return "_I4&STYLES=WATERRETAINED"; // Water retained in the snow pack
    //return "_I5&STYLES=SNOWMASS"; // Snow mass
    //return "_I8&STYLES=ICETHICK"; // Sea ice thickness
    //return "_WGE&STYLES=MS2KTSGUST"; // Windgust estimate intervals in knots
    //return "_WGE&STYLES=MS2KTS"; // Windspeed estimate in knots
    //return "_WGE&STYLES=MS2KMH"; // Windspeed estimate in km/h
    //return "_WGN&STYLES=MS2KTSGUST"; // Windgust minimum intervals in knots
    //return "_WGN&STYLES=MS2KTS"; // Windspeed minimum in knots
    //return "_WGN&STYLES=MS2KMH"; // Windspeed minimum in km/h
    //return "_WGX&STYLES=MS2KTSGUST"; // Windgust maximum intervals in knots
    //return "_WGX&STYLES=MS2KTS"; // Windspeed maximum in knots
    //return "_WGX&STYLES=MS2KMH"; // Windspeed maximum in km/h
    return "_NT&STYLES=CLOUD"; // Cloud cover
  }

  String buildDomainStamp () {
    if (WMS_type == DataType.SATELLITE_GOES)  return "east_vis_1km";
    if (WMS_type == DataType.FORECAST_HRDPS)  return "HRDPS.CONTINENTAL";
    if (WMS_type == DataType.FORECAST_RDPS)   return "RDPS.ETA";
    if (WMS_type == DataType.FORECAST_GDPS)   return "GDPS.ETA";
    return "";
  }

  void computeDownloadBoundaries (int i) {
    float lat = ((float) STATION.getLatitude());
    float lon = ((float) STATION.getLongitude());
    this.BoundariesX[i][0] = lon - TROPO_BOUNDARY_HALF_SPAN;
    this.BoundariesX[i][1] = lon + TROPO_BOUNDARY_HALF_SPAN;
    this.BoundariesY[i][0] = lat - TROPO_BOUNDARY_HALF_SPAN * funcs.cos_ang(lat);
    this.BoundariesY[i][1] = lat + TROPO_BOUNDARY_HALF_SPAN * funcs.cos_ang(lat);
  }

  String buildRequestUrl (String domainStamp, String parameterStamp, DateTimeUTC dt, int i) {
    String service = (WMS_type == DataType.SATELLITE_GOES)
      ? "https://mesonet.agron.iastate.edu/cgi-bin/wms/goes/east_vis.cgi"
      : "https://geo.weather.gc.ca/geomet";

    String link = service + "?SERVICE=WMS&REQUEST=GetMap&VERSION=1.3.0&FORMAT=image%2Fpng&TRANSPARENT=true";

    link += "&LAYERS=" + domainStamp + parameterStamp + "&WIDTH=" + nf(TROPO_DOWNLOAD_WIDTH, 0) + "&HEIGHT=" + nf(TROPO_DOWNLOAD_HEIGHT, 0);
    link += "&CRS=EPSG%3A4326&BBOX=";
    link += nf(this.BoundariesY[i][0], 0, 3) + ",";
    link += nf(this.BoundariesX[i][0], 0, 3) + ",";
    link += nf(this.BoundariesY[i][1], 0, 3) + ",";
    link += nf(this.BoundariesX[i][1], 0, 3);

    int the_hour = int(dt.hour / TROPO_deltaTime) * TROPO_deltaTime;

    String timeStamp;
    if (WMS_type == DataType.SATELLITE_GOES) {
      timeStamp = "&DATE=" + nf(dt.year, 4) + "-" + nf(dt.month, 2) + "-" + nf(dt.day, 2) + "&time=" + nf(the_hour, 2) + ":00";
    } else {
      timeStamp = nf(dt.year, 4) + "-" + nf(dt.month, 2) + "-" + nf(dt.day, 2) + "T" + nf(the_hour, 2);
    }
    link += "&TIME=" + timeStamp + ":00:00Z";

    return link;
  }

  String buildLocalFilename (int i, int LocationTimeZone, DateTimeUTC dt) {
    String fn = nf((dt.hour + LocationTimeZone) % 24, 2) + "_";
    fn += nf(int(funcs.roundTo(-1000 * this.BoundariesX[i][0], 1)), 6) + "_";
    fn += nf(int(funcs.roundTo( 1000 * this.BoundariesY[i][0], 1)), 6) + "_";
    fn += nf(int(funcs.roundTo(-1000 * this.BoundariesX[i][1], 1)), 6) + "_";
    fn += nf(int(funcs.roundTo( 1000 * this.BoundariesY[i][1], 1)), 6) + "_";
    fn += ".png";
    return fn;
  }

  boolean tryDownload (String target, String link) {
    println("Try downloading: " + link);
    try {
      saveBytes(target, loadBytes(link));
      return true;
    }
    catch (Exception e) {
      println("LINK NOT AVAILABLE:", link);
      return false;
    }
  }

  void recolorCloudLayer (String target) {
    println("\nImage processing cloud layer");
    PImage img = loadImage(target);

    // tryDownload() (above) only means the HTTP request itself didn't
    // throw - the WMS server can still answer 200 with something that
    // isn't actually a TROPO_DOWNLOAD_WIDTH x TROPO_DOWNLOAD_HEIGHT PNG
    // (an HTML error page saved under a ".png" name, a truncated
    // response, ...), which loadImage() can't decode into a real image
    // and instead quietly hands back its own tiny (often 1x1) failure
    // placeholder. Looping np up to the full WIDTH*HEIGHT below against
    // that placeholder's own much smaller pixels[] is exactly what threw
    // ArrayIndexOutOfBoundsException here (confirmed against a real
    // failure, not just in theory) - checking the actual decoded size
    // first, instead of trusting the WIDTH/HEIGHT this function was
    // asked to produce, is what import_objects_*'s own "parse what's
    // actually there, not what was expected" convention already does
    // for a malformed input file. Deleting the bad file (rather than
    // leaving it on disk) matters too: download_images()'s own
    // "if (!dir.isFile())" check above would otherwise treat this
    // corrupt file as "already downloaded" forever, silently skipping
    // every future retry.
    if ((img == null) || (img.width != TROPO_DOWNLOAD_WIDTH) || (img.height != TROPO_DOWNLOAD_HEIGHT)) {
      println("Download looks corrupt (not a " + TROPO_DOWNLOAD_WIDTH + "x" + TROPO_DOWNLOAD_HEIGHT + " image) - discarding: " + target);
      (new File(target)).delete();
      return;
    }

    img.loadPixels();

    for (int np = 0; np < (TROPO_DOWNLOAD_WIDTH * TROPO_DOWNLOAD_HEIGHT); np++) {
      int imageX = np % TROPO_DOWNLOAD_WIDTH;
      int imageY = np / TROPO_DOWNLOAD_WIDTH;
      color col = img.get(imageX, imageY);
      // alpha: col >> 24 & 0xFF; red: col >> 16 & 0xFF; green: col >> 8 & 0xFF; blue: col & 0xFF
      float colAlpha = (col >> 24 & 0xFF);
      if (colAlpha == 0) {
        img.pixels[np] = color(0, 0);
      } else {
        float colValue = (col >> 16 & 0xFF);
        img.pixels[np] = color(255 - 0.125 * colValue, colValue);
      }
    }

    img.updatePixels();
    img.save(target);
  }

  void recolorSatelliteVisibility (String target) {
    println("\nImage processing cloud layer");
    PImage img = loadImage(target);

    // Same corrupt-download guard as recolorCloudLayer()'s own, just
    // above - see that function's own comment on why this check (and
    // the delete) is needed at all.
    if ((img == null) || (img.width != TROPO_DOWNLOAD_WIDTH) || (img.height != TROPO_DOWNLOAD_HEIGHT)) {
      println("Download looks corrupt (not a " + TROPO_DOWNLOAD_WIDTH + "x" + TROPO_DOWNLOAD_HEIGHT + " image) - discarding: " + target);
      (new File(target)).delete();
      return;
    }

    img.loadPixels();

    for (int np = 0; np < (TROPO_DOWNLOAD_WIDTH * TROPO_DOWNLOAD_HEIGHT); np++) {
      int imageX = np % TROPO_DOWNLOAD_WIDTH;
      int imageY = np / TROPO_DOWNLOAD_WIDTH;
      color col = img.get(imageX, imageY);
      float colValue = (col >> 16 & 0xFF);
      float n = 3; //3.5; //4;
      if (colValue < 255 / n) {
        img.pixels[np] = color(191, 191, 255, 255); //color(0,0);
      } else {
        img.pixels[np] = color((255 - colValue) * n / (n - 1), 255);
      }
    }

    img.updatePixels();
    img.save(target);
  }

  // Whether the currently-displayed day (impactDisplayDay, via
  // SHADE_DATE_ANGLE - same date ShadeViewport()/sun3D.pde/moon3D.pde
  // already show) is the one this WMS layer actually has data for.
  // Tropo3D's own download/cache (load_images(), currentUTC() above) is
  // always anchored to the real wall-clock "now" (getNow_inUTC(), i.e.
  // Processing's own year()/month()/day()/hour() - not TIME.beginDay, not
  // SHADE_DATE_ANGLE) - a live weather WMS feed has no forecast for an
  // arbitrary date the study's own day-stepping (impactDisplayDay/
  // STUDY.dayIncrement, which can represent any date range a project
  // happens to be configured for) might be showing, only for whatever
  // real day it was actually downloaded for. TROPO_timeSteps (24, one
  // slot per hour) is sized for exactly one calendar day's worth of data,
  // not a multi-day forecast window, so this is a single-day match, not a
  // "close enough" range: impactDayToDayOfYear(impactDisplayDay)
  // (shadeViewport3D.pde) against today's own day-of-year
  // (TIME.convert2Date(), the same 0-364 Jan-1-is-0 convention).
  // Deliberately stays on this year-less, generic-calendar comparison
  // even though impactDisplayDay can now also resolve to a specific
  // real year (impactDayToRealDate()) - a live weather feed
  // only ever has data for the real current year anyway, so comparing
  // real dates here would almost never match on any other year,
  // defeating the point of this check. "The same day of year as
  // today" stays the right question to ask, not a leftover from
  // before this app's date model could express a real year at all.
  boolean selectedDayHasForecastAvailable () {
    int simulatedDayOfYear = impactDayToDayOfYear(impactDisplayDay);

    int[] nowUTC = getNow_inUTC();
    int todayDayOfYear = TIME.convert2Date(nowUTC[1], nowUTC[2]);

    return simulatedDayOfYear == todayDayOfYear;
  }

  boolean shouldDraw (int target_window) {
    if (!this.displaySurface || !this.displayTexture) return false;
    if (target_window == TypeWindow.STUDY) return false;
    if (!this.selectedDayHasForecastAvailable()) return false;
    return true;
  }

  float clamp01 (float value) {
    if (value > 1) return 1;
    if (value < 0) return 0;
    return value;
  }

  boolean allUVsInRange (FaceVertex[] subFace) {
    for (int s = 0; s < subFace.length; s++) {
      if (subFace[s].u < 0 || subFace[s].u > 1) return false;
      if (subFace[s].v < 0 || subFace[s].v > 1) return false;
    }
    return true;
  }

  void draw (int target_window) {
    if (!shouldDraw(target_window)) return;

    int n_Map = this.i_Map();
    if (this.Filenames[n_Map].equals("")) return; // not to display empty images

    if (target_window == TypeWindow.HTML || target_window == TypeWindow.OBJ3D) {
      writeMaterial(target_window, n_Map);
    }

    float ScaleX  = (this.BoundariesX[n_Map][1] - this.BoundariesX[n_Map][0]) / LONGITUDE_SPAN;
    float ScaleY  = (this.BoundariesY[n_Map][1] - this.BoundariesY[n_Map][0]) / LATITUDE_SPAN;
    float CEN_lon = 0.5 * (this.BoundariesX[n_Map][0] + this.BoundariesX[n_Map][1]);
    float CEN_lat = 0.5 * (this.BoundariesY[n_Map][0] + this.BoundariesY[n_Map][1]);

    float r = FLOAT_r_Earth + parameterAltitude;

    num_vertices_added = 0;

    int end_turn = (target_window == TypeWindow.OBJ3D) ? 3 : 1;

    // Tiles this tile's own boundary edges (BoundariesY/X[n_Map]) with
    // whole lat_step x lon_step cells, rather than the old fixed global
    // (90, 180) origin stepping across the WHOLE globe: a cell only gets
    // drawn when it (and its 3 neighbors, via the s==1/2/3 corner
    // adjustments in buildSubFace()) falls ENTIRELY inside the tile's own
    // boundary (allUVsInRange() below), and the old fixed grid's own
    // integer-degree lines had no relationship to where STATION's
    // (generally fractional) lat/lon actually puts the boundary - so the
    // amount clipped off was effectively arbitrary and different on each
    // edge. That was always true, but stayed small relative to a wide
    // boundary (TROPO_BOUNDARY_HALF_SPAN used to be 5, a 10 degree span) -
    // shrink the span and the same absolute clipping becomes a large,
    // visibly off-center fraction of what's left.
    //
    // vSpan/hSpan won't generally be an exact multiple of lat_step/
    // lon_step (vSpan especially, narrowed by cos(latitude) - see
    // computeDownloadBoundaries()'s own comment - so it depends on the
    // station's own latitude, not just fixed constants), so some leftover
    // (vSlack/hSlack) is often unavoidable. The key fix versus an earlier
    // version of this loop (anchor flush against one edge, absorb all the
    // leftover on the far edge alone) is splitting that leftover evenly
    // between BOTH edges instead, so whatever sliver is lost is lost
    // equally on each side rather than mostly on just one - see the
    // vStart/hStart algebra below.
    float vSpan = this.BoundariesY[n_Map][1] - this.BoundariesY[n_Map][0];
    int vSteps = max(1, (int) (vSpan / this.lat_step));
    float vSlack = (vSpan - vSteps * this.lat_step) / 2.0;
    float vStart = this.BoundariesY[n_Map][1] - vSlack; // top edge of the first (northmost) cell

    float hSpan = this.BoundariesX[n_Map][1] - this.BoundariesX[n_Map][0];
    int hSteps = max(1, (int) (hSpan / this.lon_step));
    float hSlack = (hSpan - hSteps * this.lon_step) / 2.0;
    float hStart = this.BoundariesX[n_Map][1] - hSlack; // east edge of the first (easternmost) cell

    for (int _turn = 1; _turn <= end_turn; _turn++) {
      int f = 0;
      for (int vi = 0; vi < vSteps; vi++) {
        float Alpha = vStart - vi * this.lat_step;
        for (int hi = 0; hi < hSteps; hi++) {
          float Beta = hStart - hi * this.lon_step;
          f += 1;
          FaceVertex[] subFace = buildSubFace(Alpha, Beta, r, CEN_lon, CEN_lat, ScaleX, ScaleY);
          if (!allUVsInRange(subFace)) continue; // outside this tile's texture, nothing to draw
          drawFace(target_window, subFace, n_Map, f, _turn);
        }
      }
    }
  }

  void writeMaterial (int target_window, int n_Map) {
    if (User3D.exporterMaterialLibrary) {
      if (target_window == TypeWindow.HTML) {
        htmlOutput.println("\t\t\t\t<Appearance DEF='TropoSphere" + nf(n_Map, 0) + "'>");
      }
      if (target_window == TypeWindow.OBJ3D) {
        writeMTLHeader(n_Map);
      }
      if (this.displayTexture) {
        writeTextureMap(target_window, n_Map);
      }
    }

    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t</Appearance>");
    }

    if (target_window == TypeWindow.OBJ3D) {
      if (User3D.exporterMaintainPolygons == 1) {
        obj_lastGroupNumber += 1;
        objOutput.println("g TropoSphere" + nf(n_Map, 0));
      }
      if (User3D.exporterMaterialLibrary) {
        objOutput.println("usemtl TropoSphere" + nf(n_Map, 0));
      }
    }
  }

  void writeMTLHeader (int n_Map) {
    mtlOutput.println("newmtl TropoSphere" + nf(n_Map, 0));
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

  void writeTextureMap (int target_window, int n_Map) {
    String old_Texture_path = Folder_GEOMET + "/" + this.Filenames[n_Map];
    String the_filename = old_Texture_path.substring(old_Texture_path.lastIndexOf("/") + 1);
    String new_Texture_path = Folder_Export3D + "/" + Subfolder_exportMaps + the_filename;

    println("Copying texture:", old_Texture_path, ">", new_Texture_path);
    saveBytes(new_Texture_path, loadBytes(old_Texture_path));

    if (target_window == TypeWindow.OBJ3D) {
      mtlOutput.println("\tmap_Kd " + Subfolder_exportMaps + the_filename); // diffuse map
      mtlOutput.println("\tmap_d " + Subfolder_exportMaps + the_filename);  // alpha map
    }
    if (target_window == TypeWindow.HTML) {
      htmlOutput.println("\t\t\t\t\t<ImageTexture url='" + Subfolder_exportMaps + the_filename + "'><ImageTexture/>");
    }
  }

  FaceVertex[] buildSubFace (float Alpha, float Beta,
                                      float r, float CEN_lon, float CEN_lat, float ScaleX, float ScaleY) {
    FaceVertex[] subFace = new FaceVertex[4];

    float tb = -((float) STATION.getLongitude());
    float ta = 90 - ((float) STATION.getLatitude());

    for (int s = 0; s < 4; s++) {
      FaceVertex vtx = new FaceVertex();

      float a = Alpha;
      float b = Beta;
      if (s == 2 || s == 3) a -= this.lat_step;
      if (s == 1 || s == 2) b -= this.lon_step;

      // corner position on the troposphere shell
      float x0 = r * funcs.cos_ang(b - 90) * funcs.cos_ang(a);
      float y0 = r * funcs.sin_ang(b - 90) * funcs.cos_ang(a);
      float z0 = r * funcs.sin_ang(a);

      if (this.displayTexture) {
        float lon = b - CEN_lon;
        float lat = a - CEN_lat;
        vtx.u = (lon / ScaleX / LONGITUDE_SPAN + 0.5);
        vtx.v = (-lat / ScaleY / LATITUDE_SPAN + 0.5);
      }

      // rotate to location coordinates
      float x1 = x0 * funcs.cos_ang(tb) - y0 * funcs.sin_ang(tb);
      float y1 = x0 * funcs.sin_ang(tb) + y0 * funcs.cos_ang(tb);
      float z1 = z0;

      float x2 = x1;
      float y2 = z1 * funcs.sin_ang(ta) + y1 * funcs.cos_ang(ta);
      float z2 = z1 * funcs.cos_ang(ta) - y1 * funcs.sin_ang(ta);

      z2 -= FLOAT_r_Earth; // drop the shell below the station

      vtx.x = x2;
      vtx.y = y2;
      vtx.z = z2;
      vtx.lat = a; // kept for the WORLD target's lat/lon-based 2D projection
      vtx.lon = b;

      subFace[s] = vtx;
    }

    return subFace;
  }


  void drawFace (int target_window, FaceVertex[] subFace, int n_Map, int f, int _turn) {
    if (target_window == TypeWindow.WORLD) {
      writeFaceWORLD(subFace, n_Map);
      return;
    }
    if (target_window == TypeWindow.HTML) {
      writeFaceHTML(subFace, n_Map);
      return;
    }
    if (target_window == TypeWindow.WIN3D) {
      writeFaceWIN3D(subFace, n_Map);
      return;
    }
    if (target_window == TypeWindow.OBJ3D) {
      writeFaceOBJ(subFace, f, _turn, n_Map);
    }
  }

  void writeFaceWORLD (FaceVertex[] subFace, int n_Map) {
    WORLD.graphics.beginShape();
    WORLD.graphics.noStroke();
    if (this.displayTexture) {
      WORLD.graphics.texture(this.Map[n_Map]);
    }

    for (int s = 0; s < subFace.length; s++) {
      float lat = subFace[s].lat;
      float lon = subFace[s].lon;
      if (lon > 180) lon -= 360; // important!

      float x_point = WORLD.dX * ((1 * (lon - WORLD.oX) / 360.0) + 0.5) / WORLD.sX;
      float y_point = WORLD.dY * ((-1 * (lat - WORLD.oY) / 180.0) + 0.5) / WORLD.sY;

      WORLD.graphics.vertex(x_point, y_point,
                             subFace[s].u * this.Map[n_Map].width,
                             subFace[s].v * this.Map[n_Map].height);
    }

    WORLD.graphics.endShape(CLOSE);
  }

  void writeFaceHTML (FaceVertex[] subFace, int n_Map) {
    htmlOutput.println("\t\t\t\t<shape>");
    if (n_Map != -1) {
      htmlOutput.println("\t\t\t\t\t<Appearance USE='TropoSphere" + nf(n_Map, 0) + "'></Appearance>");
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
      htmlOutput.print(nf(subFace[s].x, 0, User3D.exporterPrecisionVertex) + " " +
                        nf(subFace[s].y, 0, User3D.exporterPrecisionVertex) + " " +
                        nf(subFace[s].z, 0, User3D.exporterPrecisionVertex));
    }
    htmlOutput.println("'></Coordinate>");

    if (n_Map != -1) {
      htmlOutput.print("\t\t\t\t\t\t<TextureCoordinate point='");
      for (int s = 0; s < subFace.length; s++) {
        if (s > 0) htmlOutput.print(",");
        float u = clamp01(subFace[s].u);
        float v = 1 - clamp01(subFace[s].v); // mirroring the image
        HTMLprintVtexture(u, v);
      }
      htmlOutput.println("'></TextureCoordinate>");
    }

    htmlOutput.println("\t\t\t\t\t</IndexedFaceSet>");
    htmlOutput.println("\t\t\t\t</shape>");
  }

  void writeFaceWIN3D (FaceVertex[] subFace, int n_Map) {
    WIN3D.graphics.strokeWeight(1);
    WIN3D.graphics.beginShape();
    WIN3D.graphics.noStroke();
    if (this.displayTexture) {
      WIN3D.graphics.texture(this.Map[n_Map]);
    }

    for (int s = 0; s < subFace.length; s++) {
      float u = clamp01(subFace[s].u);
      float v = clamp01(subFace[s].v);
      WIN3D.graphics.vertex(
        subFace[s].x * overallScale * WIN3D.scale,
        -subFace[s].y * overallScale * WIN3D.scale,
        subFace[s].z * overallScale * WIN3D.scale,
        u * this.Map[n_Map].width,
        v * this.Map[n_Map].height
      );
    }

    WIN3D.graphics.endShape(CLOSE);
  }

  void writeFaceOBJ (FaceVertex[] subFace, int f, int _turn, int n_Map) {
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
      writeOBJfaceSelection(f, n_Map);
    }
  }

  void writeOBJfaceSelection (int f, int n_Map) {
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
      objOutput.println("g TropoSphere" + nf(n_Map, 0) + "_" + nf(f, 0));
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
  }

  public void from_XML (XML xml) {    XML parent = xml.getChild(this.CLASS_STAMP);
    this.displaySurface = XML_getBoolean(parent, "displaySurface");
    this.displayTexture = XML_getBoolean(parent, "displayTexture");
  }
}

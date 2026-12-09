HashMap<String,String> parseParams(String[] parts) {
  HashMap<String,String> p = new HashMap<String,String>();
  for (int q = 1; q < parts.length; q++) {
    String[] kv = split(parts[q], ':');
    if (kv.length > 1) {
      p.put(kv[0].toLowerCase(), kv[1]);
    }
  }
  return p;
}

float getF(HashMap<String,String> p, String key, float def) {
  return p.containsKey(key) ? float(p.get(key)) : def;
}

int getI(HashMap<String,String> p, String key, int def) {
  return p.containsKey(key) ? int(p.get(key)) : def;
}

String getS(HashMap<String,String> p, String key, String def) {
  return p.containsKey(key) ? p.get(key) : def;
}

// Shared by every create/select-3D command below that takes a world-
// space x,y position (BOX/BOX2P/SPHERE/CONE/PYRAMID/HOUSEn/PERSON/
// CAMERA/OCTAHEDRON/etc./BOXSELECT/BEGINNEWGROUP) - an optional "geo:1"
// param reinterprets that command's x,y as lon,lat and converts through
// the same convert_lonlat2XY(locationLongitude, locationLatitude, ...)
// projection every GIS importer (importGeojson.pde's own
// geojsonLonLatAltToXYZ()) already bakes lon/lat/alt into once, at
// creation time, the same way. z (elevation) is never touched here -
// callers pass it straight through unchanged, exactly like every
// existing geo importer. geo defaults to 0 (ordinary world x,y,
// unchanged) when the param is absent, so this is purely additive -
// every existing script/command keeps meaning exactly what it always
// did. RECTSELECT is the one command deliberately NOT wired through
// this: its x1,y1,x2,y2 are screen-space pixels (selectRect() tests
// them against WIN3D's own perspective-projected vertices), not a
// world position, so there is no "x,y" here to reinterpret as lon,lat
// at all.
float[] applyGeoXY (HashMap<String,String> p, float x, float y) {
  if (getI(p, "geo", 0) == 1) {
    return funcs.convert_lonlat2XY((float) locationLongitude, (float) locationLatitude, x, y);
  }
  return new float[] { x, y };
}

// applyGeoXY()'s counterpart for __POLYLINE__/__SPLINE__ below, which
// parse their own key:value params by hand (no HashMap) and only know
// whether "geo:1" was given once their whole token loop has finished -
// so every point they collected along the way is converted here, once,
// in a second pass, rather than at the moment each point was read. z
// (elevation) is left untouched, same as applyGeoXY() above. Mutates
// points in place (and returns it) purely for a terser call site.
float[][] applyGeoPoints (boolean geo, float[][] points) {
  if (geo) {
    for (int i = 0; i < points.length; i++) {
      float[] xy = funcs.convert_lonlat2XY((float) locationLongitude, (float) locationLatitude, points[i][0], points[i][1]);
      points[i][0] = xy[0];
      points[i][1] = xy[1];
    }
  }
  return points;
}

// Shared by __RECTSELECT__/__BOXSELECT__ below: resolves an optional
// "mode" param ("window"/"crossing", case-insensitive) to the
// mouseButton value rectTest_vertex()/boxTest_vertex() (select3D.pde)
// already key their own window/crossing branch off of (LEFT=window,
// RIGHT=crossing - selectRect()'s own established convention, carried
// over unchanged rather than invented fresh for this). null means
// "mode wasn't given" - callers keep whatever mouseButton already is
// in that case (RectSelect's own real mouse-drag call path, which
// never passes mode:, needs that real button untouched - see
// __RECTSELECT__'s own header comment on why). Unrecognized text for
// mode falls back to the current mouseButton too, same as not
// providing it at all, rather than silently guessing which of the two
// was meant.
Integer modeToMouseButton (HashMap<String,String> p) {
  if (!p.containsKey("mode")) return null;
  String mode = p.get("mode").toLowerCase();
  if (mode.equals("window")) return LEFT;
  if (mode.equals("crossing")) return RIGHT;
  return null;
}

String __CLS__ (String[] parts) {
    String hint = "";
    UI_consoleBar.emptyCommands();
    return hint;
}

String __QUIT__ (String[] parts) {
    String hint = "";
    println();
    exit();
    return hint;
}

String __EXIT__ (String[] parts) {
    String hint = "";
    typeUserCommand = 0;
    UI_consoleBar.revise();
    return hint;
}

String __HOLD__ (String[] parts) {
    String hint = "";
    holdProject();
    return hint;
}

String __FETCH__ (String[] parts) {
    String hint = "";
    fetchProject();
    return hint;
}

String __NEW__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_New(new File(parts[1]));
    else selectFile_New();
    return hint;
}

String __OPEN__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_Open(new File(parts[1]));
    else selectFile_Open();
    return hint;
}

// The dotted, single-token path-taking counterpart to "Attempt Revise
// Schedule From Candidate"'s own bare menu-caption action (actions.pde) -
// same shape as __OPEN__/__SAVE__/__SAVE_AS__/every __IMPORT_X__ above
// and below: this is the ONLY spelling of this command that ever takes
// a path (the caption itself stays bare/dialog-only, consistent with
// SAVE.AS/IMPORT.OBJ's own documented convention). parts.length>1 is
// safe here specifically because this is the single-token switch-case
// spelling (parts[0] alone is the whole command name) - unlike a
// (args)->putAction registered under the 5-word caption itself would
// be, where a bare call's own args already has more than one element
// (one per word of the caption) with nothing to do with a path.
String __ATTEMPT_REVISE_SCHEDULE_FROM_CANDIDATE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_AttemptReviseScheduleFromCandidate(new File(parts[1]));
    else selectFile_AttemptReviseScheduleFromCandidate();
    return hint;
}

String __SAVE_AS__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_SaveAs(new File(parts[1]));
    else selectFile_SaveAs();
    return hint;
}

String __SAVE__ (String[] parts) {
    String hint = "";
    // The legacy switch (runScript.pde) keys on parts[0].toUpperCase()
    // alone, so "Save As" (and "Save As <path>") lands on case "SAVE"
    // exactly like bare "Save" does - "As" is parts[1] either way.
    // Without this check, "As" (or whatever path follows it) gets
    // treated as this command's own filename and handed straight to
    // saveProject(), which crashes/hangs: "As" has no "/" for
    // saveProject()'s own folder split to find (saveProject.pde). Catch
    // the collision here and dispatch to the real "Save As" behavior -
    // same as __SAVE_AS__ above - rather than ever letting "As" reach
    // saveProject() as a filename.
    if (parts.length > 1 && parts[1].equalsIgnoreCase("As")) {
        if (parts.length > 2) _fileSelected_SaveAs(new File(parts[2]));
        else selectFile_SaveAs();
        return hint;
    }
    if (parts.length > 1) saveProject(parts[1]);
    else saveProject(Folder_Project + "/" + ProjectName + ".xml");
    return hint;
}

// Builds the args array an IMPORT.X-style function expects (its own
// command name at [0], then whatever real arguments followed the format
// word(s) in the original "Import X ..." line) out of the tail of that
// original line. dropCount is how many leading tokens to discard -
// "Import" plus however many words the format name itself took up (1
// for "Import OBJ", 2 for "Import P6 XML"). When nothing is left after
// dropping those, the result is just {newFirst} alone (length 1) - the
// same shape a bare dotted command (e.g. "IMPORT.OBJ" with no path) has,
// so the delegated-to function's own "parts.length > 1" dialog-or-path
// check does the right thing either way.
String[] __shiftImportArgs__ (String[] parts, int dropCount, String newFirst) {
    int remaining = max(parts.length - dropCount, 0);
    String[] result = new String[1 + remaining];
    result[0] = newFirst;
    for (int i = 0; i < remaining; i++) result[1 + i] = parts[dropCount + i];
    return result;
}

// The dotted IMPORT.X cases below (and RUN.SCRIPT) are each reachable
// on their own, single-token spelling - but every "Import X" MENU
// CAPTION also starts with the same first token, "Import", so the
// legacy switch's own parts[0]-only key (runScript.pde) can never tell
// "Import OBJ ..." apart from "Import SVG ..." or "Import Commands ..."
// by parts[0] alone the way IMPORT.OBJ/IMPORT.SVG/RUN.SCRIPT each can.
// This is that one shared entry point: it reads parts[1] (the format
// word - two words for "P6 XML" specifically) to work out which real
// command was meant, reshapes the remaining tokens into that command's
// own expected args (via __shiftImportArgs__ above), and delegates.
// Without this, "Import OBJ <path>" and friends either silently
// discarded the path and opened that format's own file dialog instead
// (whichever of the 16 already had a same-named bare, no-args menu
// action reached via allActions' own trailing-word-removed match -
// runScriptDispatch.pde), or - for the rest, already listed in
// bypassAllActionsFor specifically so they'd reach this switch instead -
// failed outright with "Unrecognized command!" (parts[0] alone is
// "Import", and there was no case "IMPORT" at all until now). See
// command/README.md's own note on this for the full, previously-
// documented list of which commands hit which of those two symptoms.
String __IMPORT__ (String[] parts) {
    if (parts.length < 2) return "Unrecognized command!";
    String format = parts[1].toUpperCase();

    if (format.equals("COMMANDS")) return __RUN_SCRIPT__(__shiftImportArgs__(parts, 2, "RUN.SCRIPT"));
    if (format.equals("P6") && parts.length > 2 && parts[2].equalsIgnoreCase("XML")) {
      return __IMPORT_P6XML__(__shiftImportArgs__(parts, 3, "IMPORT.P6XML"));
    }

    switch (format) {
      case "OBJ": return __IMPORT_OBJ__(__shiftImportArgs__(parts, 2, "IMPORT.OBJ"));
      case "IFC": return __IMPORT_IFC__(__shiftImportArgs__(parts, 2, "IMPORT.IFC"));
      case "GBXML": return __IMPORT_GBXML__(__shiftImportArgs__(parts, 2, "IMPORT.GBXML"));
      case "GLB": return __IMPORT_GLB__(__shiftImportArgs__(parts, 2, "IMPORT.GLB"));
      case "STL": return __IMPORT_STL__(__shiftImportArgs__(parts, 2, "IMPORT.STL"));
      case "DXF": return __IMPORT_DXF__(__shiftImportArgs__(parts, 2, "IMPORT.DXF"));
      case "PLY": return __IMPORT_PLY__(__shiftImportArgs__(parts, 2, "IMPORT.PLY"));
      case "LAS": return __IMPORT_LAS__(__shiftImportArgs__(parts, 2, "IMPORT.LAS"));
      case "DAE": return __IMPORT_DAE__(__shiftImportArgs__(parts, 2, "IMPORT.DAE"));
      case "SVG": return __IMPORT_SVG__(__shiftImportArgs__(parts, 2, "IMPORT.SVG"));
      case "KML": return __IMPORT_KML__(__shiftImportArgs__(parts, 2, "IMPORT.KML"));
      case "CITYGML": return __IMPORT_CITYGML__(__shiftImportArgs__(parts, 2, "IMPORT.CITYGML"));
      case "GEOJSON": return __IMPORT_GEOJSON__(__shiftImportArgs__(parts, 2, "IMPORT.GEOJSON"));
      case "TOPOJSON": return __IMPORT_TOPOJSON__(__shiftImportArgs__(parts, 2, "IMPORT.TOPOJSON"));
      case "SHAPEFILE": return __IMPORT_SHAPEFILE__(__shiftImportArgs__(parts, 2, "IMPORT.SHAPEFILE"));
      default: return "Unrecognized command!";
    }
}

String __IMPORT_OBJ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportObj(new File(parts[1]));
    else selectFile_ImportObj();
    return hint;
}

String __IMPORT_IFC__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportIfc(new File(parts[1]));
    else selectFile_ImportIfc();
    return hint;
}

String __IMPORT_GBXML__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportGbxml(new File(parts[1]));
    else selectFile_ImportGbxml();
    return hint;
}

String __IMPORT_GLB__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportGlb(new File(parts[1]));
    else selectFile_ImportGlb();
    return hint;
}

String __IMPORT_STL__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportStl(new File(parts[1]));
    else selectFile_ImportStl();
    return hint;
}

String __IMPORT_DXF__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportDxf(new File(parts[1]));
    else selectFile_ImportDxf();
    return hint;
}

String __IMPORT_PLY__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportPly(new File(parts[1]));
    else selectFile_ImportPly();
    return hint;
}

String __IMPORT_LAS__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
      // Optional 3rd argument: IMPORT.LAS path maxPointIndex - sets
      // lasImportMaxPointIndex (importLas.pde) before the import itself
      // runs, the same half-open "read index [0, maxPointIndex)"
      // narrowing lasShowImportOptionsDialog()'s own max-point-index
      // field (fileSelected.pde) sets interactively, for testing against
      // a huge file without waiting on all of it. Just the max, not a
      // min too - a 4th positional argument would work the same way,
      // left out here to keep this command's own argument list short;
      // the dialog's own min field still covers that case interactively.
      // A plain positional argument (parts[2]), not parseParams()'s own
      // key:value style other commands use elsewhere in this file -
      // parts[1] here is a file PATH, which on Windows already contains
      // its own ':' (e.g. "C:\..."), so key:value parsing would risk
      // misreading the path itself.
      if (parts.length > 2) {
        try {
          lasImportMaxPointIndex = Integer.parseInt(parts[2].trim());
        }
        catch (NumberFormatException e) {
          lasImportMaxPointIndex = null;
        }
      }
      _fileSelected_ImportLas(new File(parts[1]));
    }
    else selectFile_ImportLas();
    return hint;
}

String __IMPORT_DAE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportDae(new File(parts[1]));
    else selectFile_ImportDae();
    return hint;
}

String __IMPORT_GEOJSON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportGeojson(new File(parts[1]));
    else selectFile_ImportGeojson();
    return hint;
}

String __IMPORT_P6XML__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportP6xml(new File(parts[1]));
    else selectFile_ImportP6xml();
    return hint;
}

String __IMPORT_TOPOJSON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportTopojson(new File(parts[1]));
    else selectFile_ImportTopojson();
    return hint;
}

String __IMPORT_SVG__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportSvg(new File(parts[1]));
    else selectFile_ImportSvg();
    return hint;
}

String __IMPORT_KML__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportKml(new File(parts[1]));
    else selectFile_ImportKml();
    return hint;
}

String __IMPORT_CITYGML__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportCitygml(new File(parts[1]));
    else selectFile_ImportCitygml();
    return hint;
}

String __IMPORT_SHAPEFILE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_ImportShapefile(new File(parts[1]));
    else selectFile_ImportShapefile();
    return hint;
}

String __RUN_SCRIPT__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) _fileSelected_RunScript(new File(Folder_Import + "/" + parts[1]));
    else selectFile_RunScript();
    return hint;
}

// Overrides RunStamp directly - the one real way to point a session at
// a fixed, pre-captured GEOMET/export subfolder (Folder_GEOMET/
// Folder_Export3D/Folder_Graphics/Folder_ScreenShots - updateFolders.pde -
// all include it) instead of "right now" (RunStamp's own bare-
// construction default: nf(year(),4)+nf(month(),2)+nf(day(),2)+"_"+
// nf(hour(),2), the real system clock at startup). No putValueAction()
// for this one - it's a plain String, not a float/int/boolean spinner
// value the usual command family handles - so it's its own small
// switch-case command instead, the same shape as SAVE.AS/RUN.SCRIPT.
// Only takes effect for folders derived AFTER this runs (NEW's own
// update_project_folders() call, say) - it doesn't retroactively change
// any Folder_* a project switch already derived before this line.
String __RUN_STAMP__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) RunStamp = parts[1];
    else hint = "RUN.STAMP ?";
    return hint;
}

// Overrides getNow_inUTC()'s own idea of "right now" (overrideNowYear/
// Month/Day/Hour - getNowInUtc.pde) - a single "YYYYMMDD_HH" argument,
// the exact same shape RUN.STAMP's own RunStamp value already is (and
// still fully distinct from it - this overrides getNow_inUTC()'s "right
// now", RUN.STAMP overrides RunStamp's own folder-naming value - just
// no longer spelled two different ways for what's otherwise the same
// one real moment in a script like terrain.svs). See getNowInUtc.pde's
// own comment on why this exists: Tropo3D.selectedDayHasForecastAvailable()
// (and anything else gated on real-clock "now") can otherwise never pass
// against a fixed, pre-captured fixture except on the one real calendar
// day/hour it happens to be dated.
String __RUN_NOW__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
      String s = parts[1];
      overrideNowYear = int(s.substring(0, 4));
      overrideNowMonth = int(s.substring(4, 6));
      overrideNowDay = int(s.substring(6, 8));
      overrideNowHour = int(s.substring(9, 11));
    }
    else hint = "RUN.NOW ?";
    return hint;
}

String __EXPORT_OBJ_TIMESERIES__ (String[] parts) {
    String hint = "";
    exportObj_timeSeries();
    return hint;
}

String __EXPORT_OBJ_DATESERIES__ (String[] parts) {
    String hint = "";
    exportObj_dateSeries();
    return hint;
}

String __EXPORT_OBJ__ (String[] parts) {
    String hint = "";
    exportObj("");
    return hint;
}

String __EXPORT_LAS__ (String[] parts) {
    String hint = "";
    exportLas("");
    return hint;
}

String __EXPORT_RAD__ (String[] parts) {
    String hint = "";
    exportRadiance();
    return hint;
}

String __EXPORT_SCR__ (String[] parts) {
    String hint = "";
    exportAutocadScript();
    return hint;
}

String __EXPORT_GEOJSON__ (String[] parts) {
    String hint = "";
    exportGeojson();
    return hint;
}

String __EXPORT_P6XML__ (String[] parts) {
    String hint = "";
    exportP6xml();
    return hint;
}

// EXPORT.EPHEMERIS.UTC <startDate:yyyy-MM-dd> [endDate:yyyy-MM-dd]
// [stepMinutes] [latitude] [longitude] - see exportEphemerisUtc.pde's
// own header comment for the full design (UTC-native throughout, the
// "ephemeris" XML shape, the filename convention; originally named
// EXPORT.SUNMOON.UTC, renamed once planets were accepted onto this
// feature's own roadmap). All parsing/validation lives here (this
// file's own established "return a descriptive hint string on
// failure" convention, not scheduleMenuActions.pde's printError - this
// command is dispatched through runScript.pde's switch-case, not
// putAction/allActions, same as every other dotted-caps EXPORT.*
// command), so exportEphemerisUtcCore itself can assume already-valid
// arguments.
String __EXPORT_EPHEMERIS_UTC__ (String[] parts) {
    String usage = "EXPORT.EPHEMERIS.UTC <startDate:yyyy-MM-dd> [endDate:yyyy-MM-dd] [stepMinutes] [latitude] [longitude]";
    if (parts.length < 2) return usage;

    int[] startYmd = ephemerisUtcParseDate(parts[1]);
    if (startYmd == null) return "EXPORT.EPHEMERIS.UTC: invalid start date \"" + parts[1] + "\" - use yyyy-MM-dd.";

    String endDateStr = parts.length > 2 ? parts[2] : parts[1];
    int[] endYmd = ephemerisUtcParseDate(endDateStr);
    if (endYmd == null) return "EXPORT.EPHEMERIS.UTC: invalid end date \"" + endDateStr + "\" - use yyyy-MM-dd.";

    long startEpochDay = TIME.daysFromRealCivilEpoch(startYmd[0], startYmd[1], startYmd[2]);
    long endEpochDay = TIME.daysFromRealCivilEpoch(endYmd[0], endYmd[1], endYmd[2]);
    if (endEpochDay < startEpochDay) return "EXPORT.EPHEMERIS.UTC: end date \"" + endDateStr + "\" is before start date \"" + parts[1] + "\" - backward date ranges are not supported.";

    int stepMinutes = 60;
    if (parts.length > 3) {
      try { stepMinutes = Integer.parseInt(parts[3]); }
      catch (Exception ex) { return "EXPORT.EPHEMERIS.UTC: invalid stepMinutes \"" + parts[3] + "\"."; }
    }
    if (!ephemerisUtcStepMinutesIsValid(stepMinutes)) {
      return "EXPORT.EPHEMERIS.UTC: stepMinutes must divide 60 evenly or be a whole multiple of 60 (got " + stepMinutes + ").";
    }

    boolean isOverride = false;
    double latitude = STATION.getLatitude();
    double longitude = STATION.getLongitude();
    if (parts.length > 4) {
      if (parts.length < 6) return "EXPORT.EPHEMERIS.UTC: latitude and longitude must both be given, or both omitted.";
      try { latitude = Double.parseDouble(parts[4]); }
      catch (Exception ex) { return "EXPORT.EPHEMERIS.UTC: invalid latitude \"" + parts[4] + "\"."; }
      try { longitude = Double.parseDouble(parts[5]); }
      catch (Exception ex) { return "EXPORT.EPHEMERIS.UTC: invalid longitude \"" + parts[5] + "\"."; }
      if (latitude < -90 || latitude > 90) return "EXPORT.EPHEMERIS.UTC: latitude must be between -90 and 90.";
      if (longitude < -180 || longitude > 180) return "EXPORT.EPHEMERIS.UTC: longitude must be between -180 and 180.";
      isOverride = true;
    }

    exportEphemerisUtcCore(startYmd[0], startYmd[1], startYmd[2], endYmd[0], endYmd[1], endYmd[2], stepMinutes, latitude, longitude, isOverride, parts[1], endDateStr);
    return "";
}

String __EXPORT_KML__ (String[] parts) {
    String hint = "";
    exportKml();
    return hint;
}

String __EXPORT_CITYGML__ (String[] parts) {
    String hint = "";
    exportCitygml();
    return hint;
}

String __EXPORT_SHAPEFILE__ (String[] parts) {
    String hint = "";
    exportShapefile();
    return hint;
}

String __EXPORT_DXF__ (String[] parts) {
    String hint = "";
    exportDxf();
    return hint;
}

String __EXPORT_IFC__ (String[] parts) {
    String hint = "";
    exportIfc();
    return hint;
}

String __EXPORT_STL__ (String[] parts) {
    String hint = "";
    exportStl();
    return hint;
}

String __EXPORT_PLY__ (String[] parts) {
    String hint = "";
    exportPly();
    return hint;
}

String __EXPORT_TOPOJSON__ (String[] parts) {
    String hint = "";
    exportTopojson();
    return hint;
}

String __REC_PNG__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    screenShot(".png", parts[1]);
    } else {
    screenShot(".png");
    }
    return hint;
}

String __REC_JPG__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    screenShot(".jpg", parts[1]);
    } else {
    screenShot(".jpg");
    }
    return hint;
}

String __REC_TIF__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    screenShot(".tif", parts[1]);
    } else {
    screenShot(".tif");
    }
    return hint;
}

String __REC_BMP__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    screenShot(".bmp", parts[1]);
    } else {
    screenShot(".bmp");
    }
    return hint;
}

String __MOVE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = 0;
    float dy = 0;
    float dz = 0;
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("dx")) dx = float(parameters[1]);
        else if (low_case.equals("dy")) dy = float(parameters[1]);
        else if (low_case.equals("dz")) dz = float(parameters[1]);
        }
        else {
            if (q == 1) dx = float(parameters[0]);
        else if (q == 2) dy = float(parameters[0]);
        else if (q == 3) dz = float(parameters[0]);
        }
    }
    Move3D.selection(dx, dy, dz);
    }
    else {
    hint = "Move dx=? dy=? dz=?";
    }
    return hint;
}

// The following thirteen cases are mouseDragged.pde's own
// drag-response helpers (panBothAxes, panXAxis, etc.), routed through
// here the same way MOVE above already was - same "develop the
// public API, not the internal calls" reasoning as mouseClicked.pde's
// own UITASK.Create block. Each fires continuously with a varying
// per-call delta during a drag gesture (unlike every other command
// here, which a person would type once), so "+" prefixed throughout -
// same convention as mouseWheel.pde's own +* commands below, since
// both fire many times in quick succession from a continuous input
// gesture rather than once per keystroke/click - and also to keep
// them clearly distinct from key3D's similarly-named but differently-
// mechanised actions - e.g. "Turn View Left" calls
// WIN3D.reverseTransform_3DViewport(); +TurnView below does not,
// different code paths despite both adjusting rotationZ/rotationX.
// Single-value ones (dx only or dy only) take that value bare
// (parts[1]), the same simplification and for the same reason the
// mouseWheel.pde commands below already went through - typing
// "+PanViewX 0.5" instead of "+PanViewX dx=0.5" for a command with
// only one possible parameter.
//
// These are switch cases, not allActions/putAction entries, for a
// concrete reason found while first attempting the latter: allActions'
// own lookup only supports a zero-argument full-line match or a
// single-token first-word match (parts[0]) for a registered name
// followed by parameters (e.g. "start_day 15") - a multi-word name
// with parameters appended (e.g. "Drag Pan View dx=0.5 dy=-0.5")
// matches neither: the full line never equals the registered key once
// parameters are appended, and parts[0] alone ("drag") was never
// registered as its own key. Confirmed directly (a prior version of
// this registered under putAction silently no-opped on every call,
// caught by MouseDraggedTest.java's own state-checking assertions,
// not just a thrown exception) rather than assumed. Every other
// parameterized, key=value command in this file (House1, Box, Solid,
// Pyramid, Move above, ...) is a switch case for this same reason -
// single-token names are the only ones allActions' own lookup
// actually supports for anything beyond a bare, zero-argument action.
//
// Single-word (CamelCase) names, not space-separated, for the same
// reason: the switch itself matches only parts[0] (Command_CAPITAL),
// so a space-separated name would never reach its own case either -
// parts[0] alone would be compared against "+PANVIEW" whole, never
// matching. Checked against allActions directly (not assumed safe
// from the name alone) before being used; none collide, so no
// bypassAllActionsFor entry was needed here the way Solid/Camera/
// Section/Pyramid needed one.

String __$PANVIEW__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    WIN3D.positionX += 100 * dx * WIN3D.positionStep * overallScale;
    WIN3D.positionY += 100 * dy * WIN3D.positionStep * overallScale;
    view_changed();
    }
    else {
    hint = "+PanView dx=? dy=?";
    }
    return hint;
}

String __$PANVIEWX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = float(parts[1]);
    WIN3D.positionX += 100 * dx * WIN3D.positionStep * overallScale;
    view_changed();
    }
    else {
    hint = "+PanViewX ?";
    }
    return hint;
}

String __$PANVIEWY__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dy = float(parts[1]);
    WIN3D.positionY += 100 * dy * WIN3D.positionStep * overallScale;
    view_changed();
    }
    else {
    hint = "+PanViewY ?";
    }
    return hint;
}

String __$TURNTARGET__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    WIN3D.rotationZ += 10 * dx * WIN3D.rotationStep;
    WIN3D.rotationX += 10 * dy * WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
    }
    else {
    hint = "+TurnTarget dx=? dy=?";
    }
    return hint;
}

String __$TURNTARGETZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = float(parts[1]);
    WIN3D.rotationZ += 10 * dx * WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
    }
    else {
    hint = "+TurnTargetZ ?";
    }
    return hint;
}

String __$TURNTARGETX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dy = float(parts[1]);
    WIN3D.rotationX += 10 * dy * WIN3D.rotationStep;
    WIN3D.reverseTransform_3DViewport();
    view_changed();
    }
    else {
    hint = "+TurnTargetX ?";
    }
    return hint;
}

String __$ORBITSELECTIONXY__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = float(parts[1]);
    WIN3D.rotateXY_3DViewport_around_Selection(-10 * dx * WIN3D.rotationStep);
    view_changed();
    }
    else {
    hint = "+OrbitSelectionXY ?";
    }
    return hint;
}

String __$ORBITSELECTIONZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dy = float(parts[1]);
    WIN3D.rotateZ_3DViewport_around_Selection(-10 * dy * WIN3D.rotationStep);
    view_changed();
    }
    else {
    hint = "+OrbitSelectionZ ?";
    }
    return hint;
}

String __$ORBITSELECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    WIN3D.rotateXY_3DViewport_around_Selection(-10 * dx * WIN3D.rotationStep);
    WIN3D.rotateZ_3DViewport_around_Selection(-10 * dy * WIN3D.rotationStep);
    view_changed();
    }
    else {
    hint = "+OrbitSelection dx=? dy=?";
    }
    return hint;
}

String __$ORBITLAND__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = float(parts[1]);
    WIN3D.rotateXY_3DViewport_around_LandIntersection(10 * dx * WIN3D.rotationStep);
    view_changed();
    }
    else {
    hint = "+OrbitLand ?";
    }
    return hint;
}

String __$TURNVIEW__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    WIN3D.rotationZ -= 10 * dx * WIN3D.rotationStep;
    WIN3D.rotationX -= 10 * dy * WIN3D.rotationStep;
    view_changed();
    }
    else {
    hint = "+TurnView dx=? dy=?";
    }
    return hint;
}

String __$TURNVIEWX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dy = float(parts[1]);
    WIN3D.rotationX -= 10 * dy * WIN3D.rotationStep;
    view_changed();
    }
    else {
    hint = "+TurnViewX ?";
    }
    return hint;
}

String __$TURNVIEWZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float dx = float(parts[1]);
    WIN3D.rotationZ -= 10 * dx * WIN3D.rotationStep;
    view_changed();
    }
    else {
    hint = "+TurnViewZ ?";
    }
    return hint;
}

// mouseWheel.pde's own leaf handlers, the wheel-event counterpart of
// the thirteen DRAG* cases above - same reasoning (switch cases, not
// allActions, for the same single-token-only-lookup reason explained
// there; "+" prefixed instead of "Drag" to keep the two event
// sources distinct in the command list). One, handleMoveWheel, isn't
// here at all: it already builds the exact same delta MOVE's own
// Move3D.selection(dx,dy,dz) call expects, so it now calls MOVE
// directly instead of getting its own case - see mouseWheel.pde's own
// comment on it. Every name below checked against allActions directly
// before being used; none collide.

String __$HOURS__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    int oldStart = STUDY.startHour;
    int oldEnd = STUDY.endHour;
    if (wheelValue > 0) {
        STUDY.startHour += 1;
        STUDY.endHour += 1;
    }
    if (wheelValue < 0) {
        STUDY.startHour -= 1;
        STUDY.endHour -= 1;
    }
    if (STUDY.startHour < 0) STUDY.startHour = 23;
    if (STUDY.startHour > 23) STUDY.startHour = 0;
    if (STUDY.endHour < 0) STUDY.endHour = 23;
    if (STUDY.endHour > 23) STUDY.endHour = 0;
    if (oldStart != STUDY.startHour || oldEnd != STUDY.endHour) {
        reviseStudyAndRegenerate(true);
    }
    }
    else {
    hint = "+Hours ?";
    }
    return hint;
}

String __$DAYS__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    int oldJoinDays = STUDY.daysMergedCount;
    if (wheelValue > 0) STUDY.daysMergedCount += 2;
    if (wheelValue < 0) STUDY.daysMergedCount -= 2;
    if (STUDY.daysMergedCount > 366 / STUDY.endDay) STUDY.daysMergedCount = 366 / STUDY.endDay;
    if (STUDY.daysMergedCount < 1) STUDY.daysMergedCount = 1;
    if (oldJoinDays != STUDY.daysMergedCount) {
        reviseStudyAndRegenerate(false);
    }
    }
    else {
    hint = "+Days ?";
    }
    return hint;
}

// Dispatches by currentDataSource internally, same as the direct
// call it replaces - which of sampleYearStart/End,
// sampleMemberStart/End or sampleStationStart/End actually moves
// depends on state this command reads itself, not something a
// caller could usefully pass in as a parameter.
String __$SCENARIO__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (currentDataSource == dataID_climateEngineering) {
        int[] r = shiftAndClampRange(sampleYearStart, sampleYearEnd, wheelValue, climateEngineeringStart, climateEngineeringEnd);
        if (r[0] != sampleYearStart || r[1] != sampleYearEnd) {
        sampleYearStart = r[0];
        sampleYearEnd = r[1];
        reviseStudyAndRegenerate(false);
        }
    }
    if (currentDataSource == dataID_climateArchive) {
        int[] r = shiftAndClampRange(sampleYearStart, sampleYearEnd, wheelValue, climateArchiveStart, climateArchiveEnd);
        if (r[0] != sampleYearStart || r[1] != sampleYearEnd) {
        sampleYearStart = r[0];
        sampleYearEnd = r[1];
        reviseStudyAndRegenerate(false);
        }
    }
    if (currentDataSource == dataID_ensembleForecast) {
        int[] r = shiftAndClampRange(sampleMemberStart, sampleMemberEnd, wheelValue, ensembleForecastStart, ensembleForecastEnd);
        if (r[0] != sampleMemberStart || r[1] != sampleMemberEnd) {
        sampleMemberStart = r[0];
        sampleMemberEnd = r[1];
        reviseStudyAndRegenerate(false);
        }
    }
    if (currentDataSource == dataID_ensembleObservation) {
        int[] r = shiftAndClampRange(sampleStationStart, sampleStationEnd, wheelValue, ensembleObservationStart, ensembleObservationEnd);
        if (r[0] != sampleStationStart || r[1] != sampleStationEnd) {
        sampleStationStart = r[0];
        sampleStationEnd = r[1];
        reviseStudyAndRegenerate(false);
        }
    }
    }
    else {
    hint = "+Scenario ?";
    }
    return hint;
}

String __$MAPZOOM__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    int oldZoom = WORLD.zoom;
    if (wheelValue < 0) WORLD.zoom += 1;
    if (wheelValue > 0) WORLD.zoom -= 1;
    if (WORLD.zoom < 1) WORLD.zoom = 1;
    if (WORLD.zoom > 9) WORLD.zoom = 9;
    if (oldZoom != WORLD.zoom) {
        WORLD.VIEW_id = WORLD.FindGoodViewport((float) locationLongitude, (float) locationLatitude);
        WORLD.revise();
    }
    }
    else {
    hint = "+MapZoom ?";
    }
    return hint;
}

String __$ROTATESELECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float wheelValue = getF(p, "v", 0);
    float x0 = getF(p, "x0", 0);
    float y0 = getF(p, "y0", 0);
    float z0 = getF(p, "z0", 0);
    float r = 5 * -wheelValue;
    int theVector = Select3D.rotationVectorIndex;
    Rotate3D.selection(x0, y0, z0, r, theVector);
    }
    else {
    hint = "+RotateSelection v=? x0=? y0=? z0=?";
    }
    return hint;
}

String __$SCALESELECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float wheelValue = getF(p, "v", 0);
    float x0 = getF(p, "x0", 0);
    float y0 = getF(p, "y0", 0);
    float z0 = getF(p, "z0", 0);
    float s = pow(pow(2.0, 0.25), -wheelValue);
    float sx = s;
    float sy = s;
    float sz = s;
    int theVector = Select3D.scaleVectorIndex;
    if (theVector == 0) { sy = 1; sz = 1; }
    if (theVector == 1) { sz = 1; sx = 1; }
    if (theVector == 2) { sx = 1; sy = 1; }
    Scale3D.selection(x0, y0, z0, sx, sy, sz);
    }
    else {
    hint = "+ScaleSelection v=? x0=? y0=? z0=?";
    }
    return hint;
}

String __$EDITSELECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    int pEdit = int(-wheelValue);
    beginScene3DChange();
    Edit3D.selection(pEdit);
    endScene3DChange();
    }
    else {
    hint = "+EditSelection ?";
    }
    return hint;
}

String __$ZOOM__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (WIN3D.projectionTypeIndex == 1) {
        WIN3D.positionZ -= wheelValue * WIN3D.positionStep * overallScale;
    } else {
        WIN3D.zoom *= pow(2.0, wheelValue);
    }
    view_changed();
    }
    else {
    hint = "+Zoom ?";
    }
    return hint;
}

// mouseWheel.pde's own handleStudyWheel() - same exponential-step shape
// as __$ZOOM__ above (WIN3D's own viewport zoom), via STUDY.userZoom
// (viewport2D.pde's own renderFrame()). Clamped to a generous but
// bounded range so neither a long scroll nor a stray huge wheelValue
// (e.g. from a script) can zoom the graph down to nothing or out past
// any legible scale.
//
// Zooms around X_clicked/Y_clicked - mouseWheel.pde's own
// handleStudyWheel() sets these to the live mouseX/mouseY right before
// dispatching here, so for the ordinary mouse-wheel path this is
// "wherever the cursor is pointing right now". For a STUDY zoom
// triggered some other way (Ctrl+=/Ctrl+-, or a script's own
// "+StudyZoom" line) X_clicked/Y_clicked instead holds whatever the
// last click/wheel/hover position happened to leave there, which is
// just as often stale or -1 ("nothing recorded yet") as it is
// meaningful - so this only actually anchors to it when that position
// falls inside STUDY's own current panel rect (same bounds check
// handleStudyWheel() itself already uses before ever calling this),
// and otherwise falls back to the previous behavior of zooming around
// STUDY's own fixed transform origin.
//
// The anchoring math itself solves for the new userPanX/userPanY that
// keeps the SAME graph point under that screen position after the
// zoom: studyLocalXFromScreen()'s own inverse (hoverOnStudyImpact.pde)
// says a screen point's local-space x is (graphicsX - userPanX) /
// userZoom, where graphicsX = (screenX - cX) * ImageScale is itself
// independent of userZoom/userPanX - i.e. fixed here, since the mouse
// doesn't move during a single zoom step. Requiring that local x stay
// identical before and after - (graphicsX - oldPanX)/oldZoom ==
// (graphicsX - newPanX)/newZoom - and solving for newPanX given the
// ACTUAL ratio actually applied (newZoom/oldZoom, which can be less
// than the raw pow(2, wheelValue) step once clamped to [0.1, 20]) gives
// newPanX = graphicsX * (1 - factor) + factor * oldPanX; same for Y.
String __$STUDYZOOM__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);

    float oldZoom = STUDY.userZoom;
    STUDY.userZoom *= pow(2.0, wheelValue);
    STUDY.userZoom = constrain(STUDY.userZoom, 0.1, 20);
    float factor = STUDY.userZoom / oldZoom; // the ratio actually applied, after clamping

    if (isInside(X_clicked, Y_clicked, STUDY.cX, STUDY.cY, STUDY.cX + STUDY.dX / STUDY.ImageScale, STUDY.cY + STUDY.dY / STUDY.ImageScale)) {
      float graphicsX = (X_clicked - STUDY.cX) * STUDY.ImageScale;
      float graphicsY = (Y_clicked - STUDY.cY) * STUDY.ImageScale;
      STUDY.userPanX = graphicsX * (1 - factor) + factor * STUDY.userPanX;
      STUDY.userPanY = graphicsY * (1 - factor) + factor * STUDY.userPanY;
    }

    STUDY.revise();
    }
    else {
    hint = "+StudyZoom ?";
    }
    return hint;
}

// mouseDragged.pde's own handleStudyDrag() - pans STUDY's own graph by
// accumulating into STUDY.userPanX/userPanY (viewport2D.pde's own
// renderFrame()), the same dx/dy-accumulation shape __$PANVIEW__ above
// already uses for WIN3D's own positionX/positionY, just without that
// one's own positionStep/overallScale factors - STUDY.ImageScale (device-
// pixel space) is already resolved into dx/dy by handleStudyDrag() itself
// before this ever runs, so there's nothing left to scale here.
String __$STUDYPAN__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    STUDY.userPanX += dx;
    STUDY.userPanY += dy;
    STUDY.revise();
    }
    else {
    hint = "+StudyPan dx=? dy=?";
    }
    return hint;
}

String __$ELEVATION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (wheelValue > 0) WIN3D.zoom = 2 * funcs.atan_ang((1.1 / 1.0) * funcs.tan_ang(0.5 * WIN3D.zoom));
    if (wheelValue < 0) WIN3D.zoom = 2 * funcs.atan_ang((1.0 / 1.1) * funcs.tan_ang(0.5 * WIN3D.zoom));
    view_changed();
    }
    else {
    hint = "+Elevation ?";
    }
    return hint;
}

String __$SCALEOBJECTS__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (wheelValue > 0) overallScale /= pow(2.0, 0.25);
    if (wheelValue < 0) overallScale *= pow(2.0, 0.25);
    view_changed();
    }
    else {
    hint = "+ScaleObjects ?";
    }
    return hint;
}

String __$SCALESKYDOME__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (wheelValue > 0) Sky3D.radius *= pow(2.0, 0.25);
    if (wheelValue < 0) Sky3D.radius /= pow(2.0, 0.25);
    view_changed();
    }
    else {
    hint = "+ScaleSkydome ?";
    }
    return hint;
}

String __$SCALEALLMODEL__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (wheelValue > 0) {
        overallScale /= pow(2.0, 0.25);
        Sky3D.radius /= pow(2.0, 0.25);
    }
    if (wheelValue < 0) {
        overallScale *= pow(2.0, 0.25);
        Sky3D.radius *= pow(2.0, 0.25);
    }
    view_changed();
    }
    else {
    hint = "+ScaleAllModel ?";
    }
    return hint;
}

// Which of rotationX/rotationZ moves depends on User3D.targetAxisIndex,
// read internally - same as WHEELSCENARIO above, this is state the
// command reads itself rather than something a caller passes in.
String __$TARGETROLLXYZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (User3D.targetAxisIndex == 0) {
        WIN3D.rotationX += wheelValue * WIN3D.rotationStep;
        WIN3D.reverseTransform_3DViewport();
    }
    if (User3D.targetAxisIndex == 1) {
        WIN3D.rotationZ += wheelValue * WIN3D.rotationStep;
        WIN3D.reverseTransform_3DViewport();
    }
    view_changed();
    }
    else {
    hint = "+TargetRollXYZ ?";
    }
    return hint;
}

String __$CAMERAROLLXYZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    if (User3D.targetAxisIndex == 0) {
        WIN3D.rotateZ_3DViewport_around_Selection(wheelValue * WIN3D.rotationStep);
    }
    if (User3D.targetAxisIndex == 1) {
        WIN3D.rotateXY_3DViewport_around_Selection(wheelValue * WIN3D.rotationStep);
    }
    view_changed();
    }
    else {
    hint = "+CameraRollXYZ ?";
    }
    return hint;
}

String __$MOVETOWARDSSELECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.move_3DViewport_towards_Selection(pow(2, 0.5 * wheelValue));
    view_changed();
    }
    else {
    hint = "+MoveTowardsSelection ?";
    }
    return hint;
}

String __$MOVETOWARDSMOUSE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.move_3DViewport_towards_Mouse(pow(2, 0.5 * wheelValue));
    view_changed();
    }
    else {
    hint = "+MoveTowardsMouse ?";
    }
    return hint;
}

String __$POSITIONX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.positionX += wheelValue * WIN3D.positionStep * overallScale;
    view_changed();
    }
    else {
    hint = "+PositionX ?";
    }
    return hint;
}

String __$POSITIONY__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.positionY += wheelValue * WIN3D.positionStep * overallScale;
    view_changed();
    }
    else {
    hint = "+PositionY ?";
    }
    return hint;
}

String __$ROTATIONX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.rotationX += wheelValue * WIN3D.rotationStep;
    view_changed();
    }
    else {
    hint = "+RotationX ?";
    }
    return hint;
}

String __$ROTATIONZ__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float wheelValue = float(parts[1]);
    WIN3D.rotationZ += wheelValue * WIN3D.rotationStep;
    view_changed();
    }
    else {
    hint = "+RotationZ ?";
    }
    return hint;
}

String __ROTATE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    int v = 2;
    String Command_CAPITAL = parts[0].toUpperCase();
    if (Command_CAPITAL.equals("ROTATEX")) v = 0;
    if (Command_CAPITAL.equals("ROTATEY")) v = 1;
    if (Command_CAPITAL.equals("ROTATEZ")) v = 2;
    float x = 0;
    float y = 0;
    float z = 0;
    float r = 0;
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("r")) r = float(parameters[1]);
        else if (low_case.equals("x")) x = float(parameters[1]);
        else if (low_case.equals("y")) y = float(parameters[1]);
        else if (low_case.equals("z")) z = float(parameters[1]);
        }
        else {
        if (q == 1) r = float(parameters[0]);
        }
    }
    Rotate3D.selection(x, y, z, r, v);
    }
    else {
    hint = "Rotate[X|Y|Z] r=? x=? y=? z=?";
    UI_setTo_Modify_Rotate(2);
    UI_toolBar.revise();
    }
    return hint;
}

String __SCALE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float sx = 1;
    float sy = 1;
    float sz = 1;
    float x = 0;
    float y = 0;
    float z = 0;
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("s")) {sx = float(parameters[1]); sy = sx; sz = sx;}
        else if (low_case.equals("sxy")) {sx = float(parameters[1]); sy = sx;}
        else if (low_case.equals("syz")) {sy = float(parameters[1]); sz = sy;}
        else if (low_case.equals("szx")) {sz = float(parameters[1]); sx = sz;}
        else if (low_case.equals("sx")) sx = float(parameters[1]);
        else if (low_case.equals("sy")) sy = float(parameters[1]);
        else if (low_case.equals("sz")) sz = float(parameters[1]);
        else if (low_case.equals("x")) x = float(parameters[1]);
        else if (low_case.equals("y")) y = float(parameters[1]);
        else if (low_case.equals("z")) z = float(parameters[1]);
        }
        else {
        if (q == 1) {sx = float(parameters[0]); sy = sx; sz = sx;}
        }
    }
    Scale3D.selection(x, y, z, sx, sy, sz);
    }
    else {
    hint = "Scale s=? sx=? sy=? sz=? x=? y=? z=?";
    }
    return hint;
}

// Composite, same reasoning as Delete3D.selection()'s own comment: a
// single "Delete" command can target several categories at once (e.g.
// "Delete faces lines"), each already its own self-contained
// beginScene3DChange()/endScene3DChange() pair (deleteAll(), the various
// makeEmpty() calls, Delete3D.isolatedVertices_Selection()/selection())
// - without this outer pair too, each target in the same command would
// independently record its own step.
String __DELETE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    beginScene3DChange();
    for (int q = 1; q < parts.length; q++) {
        String low_case = parts[q].toLowerCase();
            if (low_case.equals("all")) deleteAll();
        else if (low_case.equals("groups")) allGroups.makeEmpty(0);
        else if (low_case.equals("model2ds")) allModel2Ds.makeEmpty(0);
        else if (low_case.equals("model1ds")) allModel1Ds.makeEmpty(0);
        else if (low_case.equals("faces")) allFaces.makeEmpty(0);
        else if (low_case.equals("lines")) allPolylines.makeEmpty(0);
        else if (low_case.equals("solids")) allSolids.makeEmpty(0);
        else if (low_case.equals("sections")) allSections.makeEmpty(0);
        else if (low_case.equals("cameras")) allCameras.makeEmpty(0);
        else if (low_case.equals("vertices")) Delete3D.isolatedVertices_Selection();
        else if (low_case.equals("selection")) Delete3D.selection();
    }
    endScene3DChange();
    }
    else {
    hint = "Delete all/selection/groups/model2ds/model1ds/vertices/faces/solids/sections/cameras";
    }
    return hint;
}

// Composite, same reasoning as __DELETE__'s own comment just above: n
// repetitions of clone (+ optional move/rotate), each already its own
// self-contained beginScene3DChange()/endScene3DChange() pair (Clone3D.
// selection()'s own sub-methods, Move3D.selection(), Rotate3D.
// selection()) - without this outer pair too, each repetition would
// independently record its own step, turning one "Copy n=5 ..." into
// up to five.
String __COPY__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int n = getI(p, "n", 1);
    float dx = getF(p, "dx", 0);
    float dy = getF(p, "dy", 0);
    float dz = getF(p, "dz", 0);
    float rx = getF(p, "rx", 0);
    float ry = getF(p, "ry", 0);
    float rz = getF(p, "rz", 0);

    beginScene3DChange();

    for (int q = 0; q < n; q++) {
        Clone3D.selection(true);
        if ((dx != 0) || (dy != 0) || (dz != 0)) Move3D.selection(dx, dy, dz);
        if (rx != 0) Rotate3D.selection(0, 0, 0, rx, 0);
        if (ry != 0) Rotate3D.selection(0, 0, 0, ry, 1);
        if (rz != 0) Rotate3D.selection(0, 0, 0, rz, 2);
    }

    endScene3DChange();
    }
    else {
    hint = "Copy n=? dx=? dy=? dz=? rx=? ry=? rz=?";
    }
    return hint;
}

String __SELECT__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    for (int q = 1; q < parts.length; q++) {
        String low_case = parts[q].toLowerCase();
            if (low_case.equals("groups")) switch_category(ObjectCategory.GROUP);
        else if (low_case.equals("model2ds")) switch_category(ObjectCategory.MODEL2D);
        else if (low_case.equals("model1ds")) switch_category(ObjectCategory.MODEL1D);
        else if (low_case.equals("vertices")) switch_category(ObjectCategory.VERTEX);
        else if (low_case.equals("faces")) switch_category(ObjectCategory.FACE);
        else if (low_case.equals("lines")) switch_category(ObjectCategory.POLYLINE);
        else if (low_case.equals("solids")) switch_category(ObjectCategory.SOLID);
        else if (low_case.equals("sections")) switch_category(ObjectCategory.SECTION);
        else if (low_case.equals("cameras")) switch_category(ObjectCategory.CAMERA);
        else if (low_case.equals("landpoints")) switch_category(ObjectCategory.TERRAIN);
    }

    for (int q = 1; q < parts.length; q++) {
        String low_case = parts[q].toLowerCase();
            if (low_case.equals("all")) Select3D.selectAll();
        else if (low_case.equals("invert")) Select3D.invertSelection();
        else if (low_case.equals("nothing")) Select3D.deselectAll();
        else if (low_case.equals("last")) {
            // Optional trailing count - "Select groups last 4" selects
            // the 4 most-recently-created Groups in one call instead of
            // 4 separate create -> Select Groups Last -> link cycles
            // (one per column/row/etc. just created). No count, or a
            // non-numeric next token (most commonly none at all, the
            // ordinary "Select faces last" case, but also a category
            // word landing right after "last" instead of before it,
            // e.g. "Select last groups") falls back to the existing
            // single-object behavior unchanged - consumed only when it
            // actually parses as a count, so it's never misread as a
            // second, unrelated category/action word of its own.
            int n = 1;
            if (q + 1 < parts.length) {
                try {
                    n = Integer.parseInt(parts[q + 1]);
                    q++; // consume the count so the outer loop doesn't also re-examine it
                }
                catch (NumberFormatException e) { /* no count given - just "last" */ }
            }
            Select3D.selectLastN(n);
        }
    }

    view_changed();
    }
    else {
    hint = "Select all/last/nothing/invert/groups/model2ds/model1ds/vertices/faces/solids/sections/cameras/terrainpoint - 'last' may take a trailing count, e.g. 'Select groups last 4'";
    }
    return hint;
}

// mouseReleased.pde's own performGetLengthMeasurement() - the ray
// casting that turns the two click points into (x1,y1,z1)/(x2,y2,z2)
// world coordinates stays in mouseReleased.pde (castClickToWorld()
// is state-dependent on the current mouse button and viewport, the
// same reason mouseClicked.pde's own computeCreateParams() stays
// local rather than being recomputed inside a command). This command
// picks up from there: the straightDist/dxRot/dyRot/dzRot math and
// which of User3D.creatorLength/Width/Height actually gets written
// depends on User3D.toolParameterModifier, read internally the same
// way +SCENARIO/+TARGETROLLXYZ read their own dispatch state above.
String __GETLENGTH__ (String[] parts) {
    String hint = "";
    if (parts.length > 6) {
    HashMap<String,String> p = parseParams(parts);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);

    float dx = x2 - x1;
    float dy = y2 - y1;
    float dz = z2 - z1;

    float dxRot = dx * funcs.cos_ang(-WIN3D.rotationZ) - dy * funcs.sin_ang(-WIN3D.rotationZ);
    float dyRot = dx * funcs.sin_ang(-WIN3D.rotationZ) + dy * funcs.cos_ang(-WIN3D.rotationZ);
    float dzRot = dz;

    float straightDist = dist(x1, y1, z1, x2, y2, z2);

    switch (User3D.toolParameterModifier) {
        case 0:
        User3D.creatorLength = straightDist;
        break;
        case 1:
        User3D.creatorWidth = straightDist;
        break;
        case 2:
        User3D.creatorHeight = straightDist;
        break;
        case 3:
        User3D.creatorLength = abs(dxRot);
        User3D.creatorWidth = abs(dyRot);
        User3D.creatorHeight = abs(dzRot);
        break;
        case 4:
        User3D.creatorLength = abs(dxRot);
        User3D.creatorWidth = abs(dyRot);
        break;
    }

    UI_rollout.revise();
    }
    else {
    hint = "GetLength x1=? y1=? z1=? x2=? y2=? z2=?";
    }
    return hint;
}


// mouseReleased.pde's own performRectSelect() - the corner1x/y,
// corner2x/y it passes are already in WIN3D's local viewport
// coordinates (screen position minus the viewport's own center),
// computed from the drag rectangle; this command just takes those
// four numbers and calls Select3D.selectRect(...) with them
// unchanged. The rectangle's own on-screen outline (drawn once more
// right before this fires) stays in mouseReleased.pde: that's a
// rendering side effect, not a selection-data change, the same
// distinction RecordFrame() calls elsewhere in this codebase are
// left direct for.
//
// Window vs crossing (selectRect()'s own rectTest_vertex()-driven
// convention) comes from whatever mouseButton already is at the
// moment this runs - correct for performRectSelect()'s own call,
// which fires from inside mouseReleased() while the real button is
// still set exactly as the drag itself left it, but genuinely
// undefined for this command typed or scripted on its own: there's
// no real click behind it, so mouseButton is just whatever the last
// unrelated mouse event happened to leave it as. The optional "mode"
// param (window/crossing - modeToMouseButton() just above) fixes
// that for a typed/scripted call: when given, it temporarily
// overrides mouseButton for the duration of this call and restores it
// after (same established trick __LEFTCLICK__'s own header comment
// documents), so a script can state its own intended mode explicitly
// rather than inheriting accidental global state. Left out entirely
// (as performRectSelect()'s own call always does), behavior is
// unchanged from before this param existed.
String __RECTSELECT__ (String[] parts) {
    String hint = "";
    if (parts.length > 3) {
    HashMap<String,String> p = parseParams(parts);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    Integer modeButton = modeToMouseButton(p);
    int savedButton = mouseButton;
    if (modeButton != null) mouseButton = modeButton;
    Select3D.selectRect(x1, y1, x2, y2);
    mouseButton = savedButton;
    view_changed();
    }
    else {
    hint = "RectSelect x1=? y1=? x2=? y2=? [mode=window|crossing]";
    }
    return hint;
}

// The world-space AABB counterpart to __RECTSELECT__ just above -
// Select3D.selectBox() (select3D.pde's own header comment on how it
// mirrors selectRect() itself, category by category, minus Group).
// Unlike RectSelect, there's no live mouse-drag call path feeding
// this one a real mouseButton to fall back on - BoxSelect only ever
// runs typed or scripted - so "mode" defaults to "window" rather than
// silently inheriting whatever mouseButton last happened to be left
// as (the same gap __RECTSELECT__'s own header comment just above
// flags for an unscripted RectSelect call). mouseButton is
// temporarily overridden for the duration of the call and restored
// after either way, same trick as __LEFTCLICK__/__RECTSELECT__'s own
// mode handling.
String __BOXSELECT__ (String[] parts) {
    String hint = "";
    if (parts.length > 5) {
    HashMap<String,String> p = parseParams(parts);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float[] geoXY1 = applyGeoXY(p, x1, y1); // optional geo:1 - each corner converted independently
    x1 = geoXY1[0];
    y1 = geoXY1[1];
    float[] geoXY2 = applyGeoXY(p, x2, y2);
    x2 = geoXY2[0];
    y2 = geoXY2[1];
    Integer modeButton = modeToMouseButton(p);
    int savedButton = mouseButton;
    mouseButton = (modeButton != null) ? modeButton : LEFT; // "window" is the default mode when none is given
    Select3D.selectBox(x1, y1, z1, x2, y2, z2);
    mouseButton = savedButton;
    view_changed();
    }
    else {
    hint = "BoxSelect x1=? y1=? z1=? x2=? y2=? z2=? [mode=window|crossing]";
    }
    return hint;
}


// Simulate a left/right click at a given point in the 3D viewport
// (x/y are viewport-local, the same Image_X/Image_Y
// mouseClicked.pde's own WIN3D.include block computes from the real
// click position) - mouseClicked.pde's handleWin3DClickAt(...) does
// everything else (ray casting, LookAtDirection, Pick/Assign, Move,
// Create). mouseButton is temporarily overridden for the duration of
// the call and restored after, since handleWin3DClickAt checks the
// real global directly in three places rather than taking it as a
// parameter - the same way a real mouse event would have already
// left it set.
String __LEFTCLICK__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    int savedButton = mouseButton;
    mouseButton = LEFT;
    handleWin3DClickAt(x, y);
    mouseButton = savedButton;
    }
    else {
    hint = "LeftClick x=? y=?";
    }
    return hint;
}

String __RIGHTCLICK__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    int savedButton = mouseButton;
    mouseButton = RIGHT;
    handleWin3DClickAt(x, y);
    mouseButton = savedButton;
    }
    else {
    hint = "RightClick x=? y=?";
    }
    return hint;
}

// MAPLEFTCLICK (the left-click counterpart that used to sit here) is gone -
// a real left click on the map pins a hover point now (mouseClicked.pde's
// own WORLD click handling), not this map-click-to-act behavior, so there
// was nothing left for it to simulate. MAPRIGHTCLICK remains: a real
// right click still reaches handleWorldClickAt() (placing STATION and
// zooming in to confirm), so this still simulates that.
String __MAPRIGHTCLICK__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    int savedButton = mouseButton;
    mouseButton = RIGHT;
    handleWorldClickAt(x, y);
    mouseButton = savedButton;
    }
    else {
    hint = "MapRightClick x=? y=?";
    }
    return hint;
}

String __HOVER__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
        int[][] points = new int [0][2];
        for (int q = 1; q < parts.length; q++) {
            String[] parameters = split(parts[q], ':');
            if (parameters.length > 0) {
                String[] xy = split(parts[q], ",");
                if (xy.length > 1) {
                    int[][] newPoint = {{int(xy[0]), int(xy[1])}};
                    points = (int[][]) concat(points, newPoint);
                }
            }
        }

        allHoverPoints = (points.length > 0) ? points : null;
        drawAllHovers();
    }
    else {
        hint = "Hover x1,y1 x2,y2 etc.";
    }
    return hint;
}

String __CLEARHOVER__ (String[] parts) {
    String hint = "";
    allHoverPoints = null;
    drawAllHovers();
    return hint;
}

String __PERSON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    String t = "PEOPLE";
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    beginScene3DChange();
    allModel2Ds.create(t, m, x, y, z, 2.5);
    // Was view_changed() - a plain redraw signal, not the structural-edit
    // one. __TREE2__ right below calls endScene3DChange() for the exact
    // same kind of create() call; this one never did, so a person added
    // this way (the click-to-create "Person" command - mouseClicked.pde's
    // CREATE.Person case runs exactly this) never bumped the WIN3D
    // retained-mode caches (harmless here, since Model2Ds draws immediate-
    // mode, not through a cached PShape - see faces.pde's own cache for
    // the kind of thing this WOULD have broken) and, now, never recorded
    // an undo step either - the actual bug behind "add a person, undo
    // doesn't remove it": no history entry existed to undo back to.
    endScene3DChange();
    }
    else {
    hint = "Person m=? x=? y=? z=?";
    UI_setTo_Create_Person();
    }
    return hint;
}

String __TREE2__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    String t = "TREES";
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float h = getF(p, "h", 10.0);
    if (h != 0) {
        beginScene3DChange();
        allModel2Ds.create(t, m, x, y, z, h);
        endScene3DChange();
    }
    }
    else {
    hint = "Tree2 m=? x=? y=? z=? h=?";
    UI_setTo_Create_Tree();
    }
    return hint;
}

String __TREE1__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {

    int m = 0;
    int seed = -1;
    int degree = 8;
    float x = 0;
    float y = 0;
    float z = 0;
    float h = 10;
    float r = 0;
    float tilt = 60;
    float twist = 137.5;
    float ratio = 0.8;
    float base = 2.0;
    float trunk = 1.0;
    float leaf = 0.1;
    boolean geo = false;

    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("m")) m = int(parameters[1]);
        else if (low_case.equals("seed")) seed = int(parameters[1]);
        else if (low_case.equals("degree")) degree = int(parameters[1]);
        else if (low_case.equals("x")) x = float(parameters[1]);
        else if (low_case.equals("y")) y = float(parameters[1]);
        else if (low_case.equals("z")) z = float(parameters[1]);
        else if (low_case.equals("h")) h = float(parameters[1]);
        else if (low_case.equals("r")) r = float(parameters[1]);
        else if (low_case.equals("tilt")) tilt = float(parameters[1]);
        else if (low_case.equals("twist")) twist = float(parameters[1]);
        else if (low_case.equals("ratio")) ratio = float(parameters[1]);
        else if (low_case.equals("base")) base = float(parameters[1]);
        else if (low_case.equals("trunk")) trunk = float(parameters[1]);
        else if (low_case.equals("leaf")) leaf = float(parameters[1]);
        else if (low_case.equals("geo")) geo = (int(parameters[1]) == 1);
        }
    }
    if (geo) { // optional geo:1 - x,y read as lon,lat
        float[] geoXY = funcs.convert_lonlat2XY((float) locationLongitude, (float) locationLatitude, x, y);
        x = geoXY[0];
        y = geoXY[1];
    }
    if (h != 0) {
        beginScene3DChange();
        allModel1Ds.create(m, seed, degree, x, y, z, h, r, tilt, twist, ratio, base, trunk, leaf);
        endScene3DChange();
    }
    }
    else {
    hint = "Tree1 m=? seed=? degree=? x=? y=? z=? h=? r=? tilt=? twist=? ratio=? base=? trunk=? leaf=?";
    UI_setTo_Create_allModel1Ds();
    }
    return hint;
}

String __BOX2P__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float[] geoXY1 = applyGeoXY(p, x1, y1); // optional geo:1 - each corner converted independently
    x1 = geoXY1[0];
    y1 = geoXY1[1];
    float[] geoXY2 = applyGeoXY(p, x2, y2);
    x2 = geoXY2[0];
    y2 = geoXY2[1];
    if ((x2 - x1 != 0) && (y2 - y1 != 0) && (z2 - z1 != 0)) {
        Create3D.add_Box_Corners(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2);
    }
    }
    else {
    hint = "Box2P m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=?";
    UI_setTo_Create_Box();
    }
    return hint;
}

String __BOX__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_Box_Core(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, r);
    }
    }
    else {
    hint = "Box m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? r=?";
    UI_setTo_Create_Box();
    }
    return hint;
}

String __PYRAMID__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_Pyramid_Core(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, r);
    }
    }
    else {
    hint = "Pyramid m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? r=?";
    UI_setTo_Create_Pyramid();
    }
    return hint;
}

String __HOUSE3__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float h = getF(p, "h", 3);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_House3_Core(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, h, r);
    }
    }
    else {
    hint = "House3 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? dh=? r=?";
    UI_setTo_Create_House3();
    }
    return hint;
}

String __HOUSE2__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float h = getF(p, "h", 3);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_House2_Core(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, h, r);
    }
    }
    else {
    hint = "House2 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? dh=? r=?";
    UI_setTo_Create_House2();
    }
    return hint;
}

String __HOUSE1__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", -1);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float h = getF(p, "h", 3);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_House1_Core(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, h, r);
    }
    }
    else {
    hint = "House1 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? dh=? r=?";
    UI_setTo_Create_House1();
    }
    return hint;
}

String __CYLINDER__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 16);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    // The hint below has always documented dx/dy/dz (independent
    // widths, matching add_SuperCylinder's own rx/ry/rz - an
    // elliptical, not just circular, cross-section), but this case
    // only ever read a single uniform d and h - found while routing
    // mouseClicked.pde's own SUPERCYLINDER case (which does pass
    // independent rx/ry/rz) through this command, where a uniform-only
    // d would have silently collapsed any non-circular cylinder back
    // to circular. d/h are kept as fallback defaults for dx/dy/dz
    // rather than removed, so any existing "Cylinder d=... h=..."
    // caller keeps working unchanged.
    float d = getF(p, "d", 6);
    float h = getF(p, "h", 6);
    float dx = getF(p, "dx", d);
    float dy = getF(p, "dy", d);
    float dz = getF(p, "dz", h);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_SuperCylinder(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, deg, r);
    }
    }
    else {
    hint = "Cylinder m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?";
    UI_setTo_Create_Cylinder();
    }
    return hint;
}

String __CONE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 16);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float h = getF(p, "h", 6);
    float dx = getF(p, "dx", d);
    float dy = getF(p, "dy", d);
    float dz = getF(p, "dz", h);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_Cone(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, deg, r);
    }
    }
    else {
    hint = "Cone m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?";
    UI_setTo_Create_Cone();
    }
    return hint;
}

// Never had a case here at all - found while routing
// mouseClicked.pde's own UITASK.Create Parametric branch (GROUP
// category) through the public commands, the same way House1/2/3
// just were: UI_setTo_Create_Parametric(int n) already existed
// (n is the parametric surface type index, matching
// User3D.creatorParametricTypeIndex, the same value
// add_ParametricSurface's own n parameter expects), so the
// supporting pieces were already there - just never wired into this
// switch. dx/dy/dz halved the same way as every other shape command
// here (full widths in, half-widths to Create3D.add_ParametricSurface).
String __PARAMETRIC__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int n = getI(p, "n", 0);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float r = getF(p, "r", 0);
    float k = getF(p, "k", 0.5); // no longer read by any branch - n==7 Torus used to be the only reader, and it's now described directly by router/rinner below instead
    float router = getF(p, "router", 1); // only n==7 (Torus) reads this - the ring's own outer radius; matches User3D.creatorTorusOuterRadius's own current field-declaration default, so a bare "Parametric n=7 ..." line with no router: gets the same ring the Create menu would give today
    float rinner = getF(p, "rinner", 0); // only n==7 (Torus) reads this - the ring's own inner (hole) radius; matches User3D.creatorTorusInnerRadius's own current field-declaration default

    // u/v grid-resolution defaults, chosen per-n. Baseline is 24 (more
    // divisors than 20 - 2,3,4,6,8,12 - so turns/twists/coefficients that
    // aren't nice round halves, like Seashell's own sturns=2.5, land on
    // grid lines more often instead of needing interpolation), bumped to
    // 36 for a "smooth" bucket of shapes that benefit from a visibly
    // finer grid - 36 chosen (over the old bump target of 40) because it
    // matches User3D.creatorParametricStepsU/V's own default exactly, so
    // a shape built from a bare script line (no u=/v= at all) and the
    // same shape built from the Create menu now land on the same
    // resolution instead of two different ones. n=0/6's own u domain is
    // only half as wide as every other n's (start_u=0 instead of -1,
    // add_ParametricSurface's own "if ((n == 0) || (n == 6)) start_u = 0"
    // line), so those two (and n=8/9, the same "half-width u" shapes)
    // keep u at the baseline instead of also being bumped - the same
    // point density along u as every other bumped shape gets, since
    // their own u only covers half the domain to begin with.
    int defaultStepsU = 24;
    int defaultStepsV = 24;
    if ((n == 0) || (n == 4) || (n == 5) || (n == 6) || (n == 7) || (n == 8) || (n == 9) || (n == 10) || (n == 11) || (n == 12) || (n == 13) || (n == 14) || (n == 17) || (n == 18) || (n == 19) || (n == 20) || (n == 21) || (n == 22) || (n == 23) || (n == 24) || (n == 26)) {
      defaultStepsV = 36;
      defaultStepsU = ((n == 0) || (n == 6) || (n == 8) || (n == 9)) ? 24 : 36; // n==19/20/21/22/23/24/26 all use the full -1..1 u domain like n==7/18, not the half-width n==0/6/8/9 use, so they're bumped on both axes too - n==25/27 are open quad plates, not closed revolutions, so they're left at the baseline like n==2/3 Egg-Crate/Saddle
    }
    int u = getI(p, "u", defaultStepsU);
    int v = getI(p, "v", defaultStepsV);

    // 12 more shape-specific knobs, each read by only the one (or two,
    // kept independent) n branches named - defaults here match
    // add_ParametricSurface's own former hardcoded constants exactly,
    // so any older "Parametric n=... ..." script line, saved before
    // these existed, keeps behaving exactly as it always did.
    float hdome = getF(p, "hdome", 2); // n==9 Paraboloid Dome
    float hhyp = getF(p, "hhyp", 0.5); // n==10 Hyperboloid of Revolution - brought down from 2 (and an intermediate 1) so its width/depth (r reaches sqrt(1.25)=1.118x the nominal half-extent at this value) sit much closer to the nominal dx/dy box, at the cost of a shorter shape (height now 1.118's own counterpart, v*hhyp, instead of the original's much taller reach).
    float turns = getF(p, "turns", 2); // n==11 Helicoid
    float hcat = getF(p, "hcat", 0.5); // n==12 Catenoid - brought down from 2 (and an intermediate 1) so its width/depth (r=cosh(0.5)=1.128x the nominal half-extent at this value) sit much closer to the nominal dx/dy box, at the cost of a shorter shape.
    float tmax = getF(p, "tmax", 1.9612); // n==14 Tractricoid - the root of t-tanh(t)=1, so the raw z range lands at exactly 1.0 (height 3.0) instead of 2's own 1.036 (height 3.108).
    float swidth = getF(p, "swidth", 0.38 * PI); // n==16 Scherk's Surface - brought down from 0.45*PI so the shape's own height sits right at the nominal dz box instead of nearly double it.
    float tmaxd = getF(p, "tmaxd", 1.9612); // n==17 Dini's Surface - same corrected value as n==14's own tmax above (its own independent field), so its base height contribution matches; the twist term on top is unchanged, so this shape still climbs higher than a plain Tractricoid.
    float twist = getF(p, "twist", 0.2); // n==17 Dini's Surface
    float sturns = getF(p, "sturns", 2.5); // n==18 Seashell
    float sgrowth = getF(p, "sgrowth", 4); // n==18 Seashell - the log-spiral's own curvature now, no longer tied to final size (souter/sinner below set that directly, the same way router/rinner do for n==7 Torus); stube is no longer read (see below)
    float shs = getF(p, "shs", 0.76); // n==18 Seashell - scaled by the same 0..1 growth ramp as souter/sinner below rather than the old (R-1) term's own tiny range, so this default is much smaller than the old one (4.75) for the same ~3.0 nominal height
    float stube = getF(p, "stube", 0.25); // n==18 Seashell - no longer read by any branch, same "kept for position, replaced by explicit radii" treatment as k above; souter/sinner below describe the shell's own tube directly instead
    float souter = getF(p, "souter", 1.2); // n==18 Seashell - the ring's own farthest reach from center at the outermost coil (opening); ramps down to 0 at the apex, same role router plays for n==7 Torus
    float sinner = getF(p, "sinner", 0.72); // n==18 Seashell - the ring's own hole edge at the outermost coil (opening); ramps down to 0 at the apex together with souter above, same role rinner plays for n==7 Torus

    // 10 more knobs for n==19/20/21, added after the 31 above - same
    // "own script parameter regardless of which n is selected" idea.
    float tkp = getF(p, "tkp", 2); // n==19 Torus Knot - how many times the knot winds around the main axis
    float tkq = getF(p, "tkq", 3); // n==19 Torus Knot - how many times the knot winds through the hole; (tkp,tkq)=(2,3) is the classic trefoil knot
    float tkouter = getF(p, "tkouter", 0.75); // n==19 Torus Knot - the knot's own centerline path's farthest reach from the main axis, same role router plays for n==7 Torus's own ring - this 0.75/0.5/0.25 (3:2:1) outer:inner:tube triple reads as a visibly chunkier, more legible knot than a thinner-tube alternative while still landing exactly at the nominal dx/dy box on its own (x reaches exactly 1.00x the nominal half-extent, y and z both land under it)
    float tkinner = getF(p, "tkinner", 0.5); // n==19 Torus Knot - the knot's own centerline path's closest approach to the main axis, same role rinner plays for n==7 Torus - see tkouter above for why this particular triple was chosen
    float tktube = getF(p, "tktube", 0.25); // n==19 Torus Knot - the actual solid thickness of the knotted strand, independent of tkouter/tkinner above - see tkouter above for why this particular triple was chosen
    float stouter = getF(p, "stouter", 1); // n==20 Supertoroid - same role router plays for n==7 Torus
    float stinner = getF(p, "stinner", 0); // n==20 Supertoroid - same role rinner plays for n==7 Torus
    float stvr = getF(p, "stvr", 1); // n==20 Supertoroid - the tube (minor) cross-section's own superellipse roundness exponent; 1 reduces exactly to n==7 Torus's own circular tube
    float stur = getF(p, "stur", 1); // n==20 Supertoroid - the ring (major) footprint's own superellipse roundness exponent; 1 reduces exactly to n==7 Torus's own circular ring
    float enex = getF(p, "enex", 0.735); // n==21 Enneper Surface - how far u/v are stretched before the classic unbounded Enneper-Weierstrass parameters see them; larger values fold into more self-intersecting ruffles - brought down from an original 1.8 (which, growing cubically, put the shape's own width/depth at 5.7x the nominal dx/dy box) so it sits right at the nominal box (reaches 1.00x the nominal half-extent) instead, at the cost of a gentler ruffle by default
    float barrelaxial = getF(p, "barrelaxial", 1); // n==23 Rounded Barrel - how far v is stretched before the radius profile sees it - brought down from the real axial half-width (2) the Mesh-D1.3dx preset this shape was ported from used, so axial's own range sits right at the nominal dx/dy/dz box (reaches 1.00x the nominal half-extent) instead of 2x it, the same "brought down to fit" trade enex/monkeycoef/etc. above already make
    float hourglassaxial = getF(p, "hourglassaxial", 1); // n==24 Pinched Hourglass - same idea as barrelaxial just above, for its own independent axial stretch, brought down from the same real 2 to the same 1 for the same "sits right at the nominal box" reason
    float twistaxial = getF(p, "twistaxial", 0.7906); // n==25 Twisted Paraboloid - how far u/v are stretched before the formula sees them - brought down from the real -2..2 domain Box_F.3dx/Box_E.3dx both used to sqrt(0.625), the value solving 2*twistaxial^2-0.25=1 (z's own max, landing right at the nominal dz box; x/y land under +-0.87 for free at this same value - see n==25's own comment in create3D.pde for why)
    float twistamt = getF(p, "twistamt", 10); // n==25 Twisted Paraboloid - the degree coefficient the position-dependent rotation angle is scaled by
    float twistpow = getF(p, "twistpow", 1); // n==25 Twisted Paraboloid - the exponent on the rotation angle's own (U*V) term; 1 is Box_F.3dx's own gentler swirl, 2 is Box_E.3dx's own steeper one
    float volcmin = getF(p, "volcmin", 2); // n==26 Morphing Superellipse Volcano - the lower end of v's own real range (the roundest, tallest ring)
    float volcmax = getF(p, "volcmax", 10); // n==26 Morphing Superellipse Volcano - the upper end of v's own real range (the most square-like, shortest ring)
    float rippfreq = getF(p, "rippfreq", 1); // n==28 Product-Sine Ripple - multiplies u*v before the sine sees it; 1 reproduces Mesh-B3.3dx's own single ripple
    float pillowfreq = getF(p, "pillowfreq", 1); // n==29 Lissajous Pillow - multiplies u and v before every cos() sees them; 1 reproduces Box-B.3dx/Mesh-F3.3dx/Sphere_A.3dx/Morph-03.3dx's own shape
    float pillowamp = getF(p, "pillowamp", 0.5); // n==29 Lissajous Pillow - multiplies x/y (not z) after the cos()/cos() sum/difference terms are computed - unlike every other new preset's knob above, pillowfreq alone can't bring this shape's own x/y (always bounded in -2..2 regardless of pillowfreq, reached at the shape's own center) down to the nominal box, so this is a true output-amplitude scale instead, the same role eggamp plays for n==2; 0.5 brings x/y from the faithful ported shape's own +-2 down to +-1
    float craterpow = getF(p, "craterpow", 2); // n==30 Four-Spike Crater - the shared exponent |u| and |v| are raised to; 2 reproduces Mesh-A2.3dx's own u^2*v^2 formula

    // A second tier of the same idea, for 4 shapes whose own constants
    // used to be bare, unnamed inline literals rather than named locals
    // - defaults here match add_ParametricSurface's own former hardcoded
    // values exactly.
    float domefreq = getF(p, "domefreq", 0.5); // n==1 Dome Surface
    float eggamp = getF(p, "eggamp", 0.5); // n==2 Egg-Crate Surface
    float monkeycoef = getF(p, "monkeycoef", 1); // n==15 Monkey Saddle - brought down from 3 so height sits right at the nominal dz box instead of nearly double it (the u^3 term alone, unaffected by this coefficient, already sets the global height extreme at any value up to ~1.89).
    float conoidline = getF(p, "conoidline", -1); // n==13 Conoid
    float conoidarch = getF(p, "conoidarch", 1); // n==13 Conoid

    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_ParametricSurface(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, n, r, k, u, v,
                                        hdome, hhyp, turns, hcat, tmax, swidth, tmaxd, twist, sturns, sgrowth, shs, stube,
                                        domefreq, eggamp, monkeycoef, conoidline, conoidarch, router, rinner, souter, sinner,
                                        tkp, tkq, tkouter, tkinner, tktube, stouter, stinner, stvr, stur, enex, barrelaxial, hourglassaxial,
                                        twistaxial, twistamt, twistpow, volcmin, volcmax, rippfreq, pillowfreq, craterpow, pillowamp);
    }
    }
    else {
    hint = "Parametric m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? n=? r=? u=? v=? hdome=? hhyp=? turns=? hcat=? tmax=? swidth=? tmaxd=? twist=? sturns=? sgrowth=? shs=? domefreq=? eggamp=? monkeycoef=? conoidline=? conoidarch=? router=? rinner=? souter=? sinner=? tkp=? tkq=? tkouter=? tkinner=? tktube=? stouter=? stinner=? stvr=? stur=? enex=? barrelaxial=? hourglassaxial=? twistaxial=? twistamt=? twistpow=? volcmin=? volcmax=? rippfreq=? pillowfreq=? craterpow=? pillowamp=?";
    UI_setTo_Create_Parametric(0);
    }
    return hint;
}

String __SPHERE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 3);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float r = getF(p, "r", 0);
    if (d != 0) {
        Create3D.add_CrystalSphere(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, deg, 0, 90 + r); // passing with isSky:0
    }
    }
    else {
    hint = "Sphere m=? tes=? lyr=? x=? y=? z=? d=? deg=? r=?";
    UI_setTo_Create_Sphere();
    }
    return hint;
}

String __SUPERSPHERE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 3);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float px = getF(p, "px", 2);
    float py = getF(p, "py", 2);
    float pz = getF(p, "pz", 2);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0) && (px > 0) && (py > 0) && (pz > 0)) {
        Create3D.add_SuperSphere(m, tes, lyr, vsb, wgt, clz, x, y, z, px, py, pz, 0.5 * dx, 0.5 * dy, 0.5 * dz, deg, r);
    }
    }
    else {
    hint = "SuperSphere m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? px=? py=? pz=? deg=? r=?";
    UI_setTo_Create_Sphere();
    }
    return hint;
}

String __CUSHION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 3);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_SuperSphere(m, tes, lyr, vsb, wgt, clz, x, y, z, CubePower, CubePower, 2, 0.5 * dx, 0.5 * dy, 0.5 * dz, deg, r);
    }
    }
    else {
    hint = "Cushion m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?";
    UI_setTo_Create_Cushion();
    }
    return hint;
}

String __OCTAHEDRON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float dx = getF(p, "dx", 6);
    float dy = getF(p, "dy", 6);
    float dz = getF(p, "dz", 6);
    float r = getF(p, "r", 0);
    if ((dx != 0) && (dy != 0) && (dz != 0)) {
        Create3D.add_Octahedron(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * dx, 0.5 * dy, 0.5 * dz, r);
    }
    }
    else {
    hint = "Octahedron m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? r=?";
    UI_setTo_Create_Octahedron();
    }
    return hint;
}

String __ICOSAHEDRON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float r = getF(p, "r", 0);
    if (d != 0) {
        Create3D.add_Icosahedron(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, r);
    }
    }
    else {
    hint = "Icosahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?";
    UI_setTo_Create_Icosahedron();
    }
    return hint;
}

String __TETRAHEDRON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float r = getF(p, "r", 0);
    if (d != 0) {
        Create3D.add_Tetrahedron(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, r);
    }
    }
    else {
    hint = "Tetrahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?";
    UI_setTo_Create_Tetrahedron();
    }
    return hint;
}

String __DODECAHEDRON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float r = getF(p, "r", 0);
    if (d != 0) {
        Create3D.add_Dodecahedron(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, r);
    }
    }
    else {
    hint = "Dodecahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?";
    UI_setTo_Create_Dodecahedron();
    }
    return hint;
}

String __POLYGONEXTRUDE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 6);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float h = getF(p, "h", 6);
    float r = getF(p, "r", 0);
    if ((d != 0) && (h != 0)) {
        Create3D.add_PolygonExtrude(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, h, deg, r);
    }
    }
    else {
    hint = "PolygonExtrude m=? tes=? lyr=? x=? y=? z=? d=? h=? deg=? r=?";
    UI_setTo_Create_Extrude();
    }
    return hint;
}

String __POLYGONHYPER__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 6);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float h = getF(p, "h", 6);
    float r = getF(p, "r", 0);
    if ((d != 0) && (h != 0)) {
        Create3D.add_PolygonHyper(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, h, deg, r);
    }
    }
    else {
    hint = "PolygonHyper m=? tes=? lyr=? x=? y=? z=? d=? h=? deg=? r=?";
    UI_setTo_Create_Crown();
    }
    return hint;
}

String __POLYGONMESH__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int deg = getI(p, "deg", 6);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 6);
    float r = getF(p, "r", 0);
    if (d != 0) {
        Create3D.add_PolygonMesh(m, tes, lyr, vsb, wgt, clz, x, y, z, 0.5 * d, deg, r);
    }
    }
    else {
    hint = "PolygonMesh m=? tes=? lyr=? x=? y=? z=? d=? deg=? r=?";
    UI_setTo_Create_Plane();
    }
    return hint;
}

String __MESH2__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float[] geoXY1 = applyGeoXY(p, x1, y1); // optional geo:1 - each corner converted independently
    x1 = geoXY1[0];
    y1 = geoXY1[1];
    float[] geoXY2 = applyGeoXY(p, x2, y2);
    x2 = geoXY2[0];
    y2 = geoXY2[1];
    if ((x1 == x2) || (y1 == y2) || (z1 == z2)) {
        Create3D.add_Mesh2(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2);
    }
    }
    else {
    hint = "Mesh2 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=?";
    }
    return hint;
}

String __MESH3__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float x3 = getF(p, "x3", 0);
    float y3 = getF(p, "y3", 0);
    float z3 = getF(p, "z3", 0);
    {
        Create3D.add_Mesh3(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2, x3, y3, z3);
    }
    }
    else {
    hint = "Mesh3 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=? x3=? y3=? z3=?";
    }
    return hint;
}

String __MESH4__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float x3 = getF(p, "x3", 0);
    float y3 = getF(p, "y3", 0);
    float z3 = getF(p, "z3", 0);
    float x4 = getF(p, "x4", 0);
    float y4 = getF(p, "y4", 0);
    float z4 = getF(p, "z4", 0);
    {
        Create3D.add_Mesh4(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4);
    }
    }
    else {
    hint = "Mesh4 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=? x3=? y3=? z3=? x4=? y4=? z4=?";
    }
    return hint;
}

String __MESH5__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float x3 = getF(p, "x3", 0);
    float y3 = getF(p, "y3", 0);
    float z3 = getF(p, "z3", 0);
    float x4 = getF(p, "x4", 0);
    float y4 = getF(p, "y4", 0);
    float z4 = getF(p, "z4", 0);
    float x5 = getF(p, "x5", 0);
    float y5 = getF(p, "y5", 0);
    float z5 = getF(p, "z5", 0);
    {
        Create3D.add_Mesh5(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, x5, y5, z5);
    }
    }
    else {
    hint = "Mesh5 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=? x3=? y3=? z3=? x4=? y4=? z4=? x5=? y5=? z5=?";
    }
    return hint;
}

String __MESH6__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x1 = getF(p, "x1", 0);
    float y1 = getF(p, "y1", 0);
    float z1 = getF(p, "z1", 0);
    float x2 = getF(p, "x2", 0);
    float y2 = getF(p, "y2", 0);
    float z2 = getF(p, "z2", 0);
    float x3 = getF(p, "x3", 0);
    float y3 = getF(p, "y3", 0);
    float z3 = getF(p, "z3", 0);
    float x4 = getF(p, "x4", 0);
    float y4 = getF(p, "y4", 0);
    float z4 = getF(p, "z4", 0);
    float x5 = getF(p, "x5", 0);
    float y5 = getF(p, "y5", 0);
    float z5 = getF(p, "z5", 0);
    float x6 = getF(p, "x6", 0);
    float y6 = getF(p, "y6", 0);
    float z6 = getF(p, "z6", 0);
    {
        Create3D.add_Mesh6(m, tes, lyr, vsb, wgt, clz, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, x5, y5, z5, x6, y6, z6);
    }
    }
    else {
    hint = "Mesh6 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=? x3=? y3=? z3=? x4=? y4=? z4=? x5=? y5=? z5=? x6=? y6=? z6=?";
    }
    return hint;
}

String __MESH__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    int m = 7;
    int tes = 0;
    int lyr = 0;
    int vsb = 1;
    int wgt = 0;
    int clz = 0;
    float[][] points = new float [0][3];
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("m")) m = int(parameters[1]);
        else if (low_case.equals("tes")) tes = int(parameters[1]);
        else if (low_case.equals("lyr")) lyr = int(parameters[1]);
        else if (low_case.equals("vsb")) vsb = int(parameters[1]);
        else if (low_case.equals("wgt")) wgt = int(parameters[1]);
        else if (low_case.equals("clz")) clz = int(parameters[1]);
        }
        else {
        String[] xyz = split(parts[q], ",");
        if (xyz.length > 2) {
            float[][] newPoint = {{float(xyz[0]), float(xyz[1]), float(xyz[2])}};
            points = (float[][]) concat(points, newPoint);
        }
        }
    }
    if (points.length > 2) {
        Create3D.add_Mesh(m, tes, lyr, vsb, wgt, clz, points);
        view_changed();
    }
    }
    else {
    hint = "Mesh m=? tes=? lyr=? x1,y1,z1 x2,y2,z2 etc.";
    UI_setTo_Create_Face();
    }
    return hint;
}

String __H_SHADE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 0);
    float w = getF(p, "w", 0);
    float a = getF(p, "a", 0);
    float b = getF(p, "b", 0);
    if ((d != 0) && (w != 0)) {
        Create3D.add_H_shade(m, tes, lyr, vsb, wgt, clz, x, y, z, d, w, a, b);
    }
    }
    else {
    hint = "H_Shade m=? tes=? lyr=? x=? y=? z=? d=? w=? a=? b=?";
    }
    return hint;
}

String __V_SHADE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    int m = getI(p, "m", 7);
    int tes = getI(p, "tes", 0);
    int lyr = getI(p, "lyr", 0);
    int vsb = getI(p, "vsb", 1);
    int wgt = getI(p, "wgt", 0);
    int clz = getI(p, "clz", 0);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float d = getF(p, "d", 0);
    float h = getF(p, "h", 0);
    float a = getF(p, "a", 0);
    float b = getF(p, "b", 0);
    if ((d != 0) && (h != 0)) {
        Create3D.add_V_shade(m, tes, lyr, vsb, wgt, clz, x, y, z, h, d, a, b);
    }
    }
    else {
    hint = "V_Shade m=? tes=? lyr=? x=? y=? z=? d=? h=? a=? b=?";
    }
    return hint;
}

String __SOLID__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float v = getF(p, "v", 1);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float px = getF(p, "px", 2);
    float py = getF(p, "py", 2);
    float pz = getF(p, "pz", 2);
    float sx = getF(p, "sx", 1);
    float sy = getF(p, "sy", 1);
    float sz = getF(p, "sz", 1);
    float rx = getF(p, "rx", 0);
    float ry = getF(p, "ry", 0);
    float rz = getF(p, "rz", 0);
    if ((px != 0) && (py != 0) && (pz != 0) && (sx != 0) && (sy != 0) && (sz != 0) && (v != 0)) {
        beginScene3DChange();
        allSolids.create(x, y, z, px, py, pz, sx, sy, sz, rx, ry, rz, v);
        endScene3DChange();
    }
    }
    else {
    hint = "Solid x=? y=? z=? px=? py=? pz=? sx=? sy=? sz=? rx=? ry=? rz=? v=?";
    UI_setTo_Create_Solid();
    }
    return hint;
}

// allGroups.beginNewGroup(...) itself has no validity guard at all
// (just appends the 9 values directly - see groups.pde), so none is
// added here either, unlike SOLID's px/py/pz/sx/sy/sz/v check just
// above - matching the direct call in mouseClicked.pde this replaces,
// which also calls it unconditionally.
String __BEGINNEWGROUP__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float x = getF(p, "x", 0);
    float y = getF(p, "y", 0);
    float z = getF(p, "z", 0);
    float[] geoXY = applyGeoXY(p, x, y); // optional geo:1 - x,y read as lon,lat when set
    x = geoXY[0];
    y = geoXY[1];
    float sx = getF(p, "sx", 1);
    float sy = getF(p, "sy", 1);
    float sz = getF(p, "sz", 1);
    float rx = getF(p, "rx", 0);
    float ry = getF(p, "ry", 0);
    float rz = getF(p, "rz", 0);
    int newGroup = allGroups.beginNewGroup(x, y, z, sx, sy, sz, rx, ry, rz);
    // geo:1 additionally stamps this group's own extraParams with the
    // raw lon/lat it was placed at (not the converted x,y above), plus
    // which numbered geo reference (geoReferences.pde) was current at
    // the time - see __REANCHORGROUP__'s own comment for why: this is
    // the one piece of "what was the site reference when this was
    // built" information a later re-anchor needs, and it can only be
    // captured now, at creation time, never reconstructed afterwards.
    if (getI(p, "geo", 0) == 1) {
    JSONObject obj = allGroups.getExtraParamsObject(newGroup);
    JSONObject geoOrigin = new JSONObject();
    geoOrigin.setFloat("lon", getF(p, "x", 0));
    geoOrigin.setFloat("lat", getF(p, "y", 0));
    geoOrigin.setInt("ref", currentGeoRefId());
    obj.setJSONObject("geoOrigin", geoOrigin);
    allGroups.setExtraParamsObject(newGroup, obj);
    }
    }
    else {
    hint = "BeginNewGroup x=? y=? z=? sx=? sy=? sz=? rx=? ry=? rz=? [geo=1]";
    }
    return hint;
}

// Re-anchors a group tagged by BEGINNEWGROUP's own geo:1 to the
// *current* site reference (locationLongitude/locationLatitude), for
// when that reference has moved since the group was built. Reads the
// group's own extraParams "geoOrigin" - the raw lon/lat it was placed
// at, stamped once, at BEGINNEWGROUP geo:1 time (see that command's own
// comment: this is the one thing a later re-anchor needs and can never
// reconstruct from the baked-in world XY alone, since the whole point
// of storing it is to remember what the reference WAS, not what it is
// now) - re-projects it against today's reference, and translates every
// member of the group by the resulting delta. Every member moves
// uniformly, geo-sourced or hand-placed alike: tracking is scoped to
// the group only (not any one member), so a group's geoOrigin means
// "this group, as a whole, is pinned to a real-world point", and mixing
// in a hand-placed detail is ordinary modeling that should travel with
// the group, not something this command can even tell apart from a
// geo-sourced member. A group with no geoOrigin (never geo:1-tagged) is
// left untouched - "ungrounded", by design, not an error. z/elevation
// is never touched - re-anchoring only ever corrects horizontal drift.
//
// Staleness is read off geoOrigin's own "ref" field (geoReferences.pde)
// rather than compared as floats - a group is behind iff its stamped
// ref isn't today's currentGeoRefId(), a plain integer check, immune
// to the "did this actually move, or is it just rounding noise"
// question a float comparison would raise. A group tagged before this
// field existed has no "ref" at all, which reads back as 0 - never
// equal to a real id (ids start at 1), so an older group is always
// treated as behind at least once, same as today's unconditional
// recompute did.
String __REANCHORGROUP__ (String[] parts) {
    String hint = "";

    ExtraParamsSelectionTarget target = currentExtraParamsSelection();
    if (target == null || !target.category.equals("group")) {
    hint = "ReanchorGroup (exactly one group must be selected)";
    return hint;
    }

    int OBJ_ID = target.index;
    JSONObject obj = allGroups.getExtraParamsObject(OBJ_ID);
    if (!obj.hasKey("geoOrigin")) {
    hint = "ReanchorGroup: this group has no geo origin (never created with BeginNewGroup's geo:1) - nothing to re-anchor";
    return hint;
    }

    JSONObject geoOrigin = obj.getJSONObject("geoOrigin");
    int storedRef = geoOrigin.hasKey("ref") ? geoOrigin.getInt("ref") : 0;
    int currentRef = currentGeoRefId();
    if (storedRef == currentRef) {
    hint = "ReanchorGroup: site reference unchanged since this group was built (or last re-anchored) - nothing to move";
    return hint;
    }

    float lon = geoOrigin.getFloat("lon");
    float lat = geoOrigin.getFloat("lat");
    float[] newXY = funcs.convert_lonlat2XY((float) locationLongitude, (float) locationLatitude, lon, lat);
    float dx = newXY[0] - allGroups.Pivots[OBJ_ID][0];
    float dy = newXY[1] - allGroups.Pivots[OBJ_ID][1];

    // Stamp this group as caught-up to the current reference either
    // way, even if dx/dy below turn out to be exactly 0 (the site
    // moved away and back to the same lon/lat, just under a later id)
    // - otherwise a group in that situation would keep reporting
    // "stale" forever despite having nothing left to correct.
    geoOrigin.setInt("ref", currentRef);
    obj.setJSONObject("geoOrigin", geoOrigin);
    allGroups.setExtraParamsObject(OBJ_ID, obj);

    if ((dx == 0) && (dy == 0)) {
    hint = "ReanchorGroup: site reference moved and back - this group's own position already matched, now marked current";
    return hint;
    }

    beginScene3DChange();

    allGroups.Pivots[OBJ_ID][0] += dx;
    allGroups.Pivots[OBJ_ID][1] += dy;

    // Polylines + Faces reference vertices through the shared allPoints
    // pool via their own node-index lists (polylines.pde's/faces.pde's
    // own "nodes" - int[][], indices not coordinates) - one "seen" table
    // across BOTH categories together, same dedup Select3D's own
    // get_Polyline_Vertices()/get_Face_Vertices() already rely on, so a
    // vertex a Polyline and a Face in this group happen to share only
    // ever moves once.
    boolean[] seen = new boolean[allPoints.getLength()];

    for (int f = allGroups.getStart_Polyline(OBJ_ID); f <= allGroups.getStop_Polyline(OBJ_ID); f++) {
    if ((0 <= f) && (f < allPolylines.nodes.length)) {
        for (int j = 0; j < allPolylines.nodes[f].length; j++) {
        int vNo = allPolylines.nodes[f][j];
        if ((vNo < seen.length) && !seen[vNo]) {
            seen[vNo] = true;
            allPoints.move(vNo, dx, dy, 0);
        }
        }
    }
    }

    for (int f = allGroups.getStart_Face(OBJ_ID); f <= allGroups.getStop_Face(OBJ_ID); f++) {
    if ((0 <= f) && (f < allFaces.nodes.length)) {
        for (int j = 0; j < allFaces.nodes[f].length; j++) {
        int vNo = allFaces.nodes[f][j];
        if ((vNo < seen.length) && !seen[vNo]) {
            seen[vNo] = true;
            allPoints.move(vNo, dx, dy, 0);
        }
        }
    }
    }

    // Model1Ds/Model2Ds/Solids each own a single stored anchor point
    // rather than a shared vertex pool - same per-index move()/
    // moveSolid() Move3D.Groups() already uses for its own (Polyline/
    // Face-less) group move.
    for (int f = allGroups.getStart_Model1D(OBJ_ID); f <= allGroups.getStop_Model1D(OBJ_ID); f++) {
    if ((0 <= f) && (f < allModel1Ds.num)) {
        allModel1Ds.move(f, dx, dy, 0);
    }
    }

    for (int f = allGroups.getStart_Model2D(OBJ_ID); f <= allGroups.getStop_Model2D(OBJ_ID); f++) {
    if ((0 <= f) && (f < allModel2Ds.num)) {
        allModel2Ds.move(f, dx, dy, 0);
    }
    }

    boolean allSolids_updated = false;
    for (int f = allGroups.getStart_Solid(OBJ_ID); f <= allGroups.getStop_Solid(OBJ_ID); f++) {
    if ((0 <= f) && (f < allSolids.DEF.length)) {
        Move3D.moveSolid(f, dx, dy, 0);
        allSolids_updated = true;
    }
    }
    if (allSolids_updated) allSolidImpacts.calculate_ImpactOnSections();

    endScene3DChange();
    view_changed();

    return hint;
}

// Same point-list/key:value syntax as __MESH__/__POLYLINE__/__SPLINE__
// above - a single pass over parts[1:], splitting each token on ':'
// first (a key:value named parameter) and on ',' otherwise (a local
// (x,y) corner). Replaces the old fixed p1x/p1y..p4x/p4y named-param
// quad: any n>=3 corners now makes a genuine n-gon section (a pentagon,
// a hexagon, ...), not just a triangle/quad - see sections.pde's own
// comment on its corners field for what that unlocks (an exact mask,
// not a bounding-rectangle approximation, for every shape this command
// can build). A command naming fewer than 3 points, or none at all,
// falls back to the same old 20x20 default rectangle a bare
// "Section x:0 y:0 z:0" used to make.
String __SECTION__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float x = 0;
    float y = 0;
    float z = 0;
    // rx/ry/rz: Euler rotation angles (rotX/rotY/rotZ, composed in that
    // order - see arbitrarySection.pde). Every section is this one
    // arbitrary-orientation shape now.
    float rx = 0;
    float ry = 0;
    float rz = 0;
    int resX = 200;
    int resY = 200;
    float[][] points = new float[0][2];

    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("x")) x = float(parameters[1]);
        else if (low_case.equals("y")) y = float(parameters[1]);
        else if (low_case.equals("z")) z = float(parameters[1]);
        else if (low_case.equals("rx")) rx = float(parameters[1]);
        else if (low_case.equals("ry")) ry = float(parameters[1]);
        else if (low_case.equals("rz")) rz = float(parameters[1]);
        else if (low_case.equals("resx")) resX = int(parameters[1]);
        else if (low_case.equals("resy")) resY = int(parameters[1]);
        }
        else {
        String[] xy = split(parts[q], ",");
        if (xy.length > 1) {
            float[][] newPoint = {{float(xy[0]), float(xy[1])}};
            points = (float[][]) concat(points, newPoint);
        }
        }
    }

    float[] cornersXY;
    if (points.length > 2) {
        cornersXY = new float[2 * points.length];
        for (int k = 0; k < points.length; k++) {
          cornersXY[2 * k] = points[k][0];
          cornersXY[2 * k + 1] = points[k][1];
        }
    } else {
        cornersXY = new float[] { -10, -10, 10, -10, 10, 10, -10, 10 };
    }

    if ((resX > 0) && (resY > 0)) {
        allSections.create(x, y, z, rx, ry, rz, cornersXY, resX, resY);
        view_changed();
    }
    }
    else {
    hint = "Section x:? y:? z:? rx:? ry:? rz:? resX:? resY:? x1,y1 x2,y2 x3,y3 etc.";
    UI_setTo_Create_Section();
    }
    return hint;
}

String __CAMERA__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    HashMap<String,String> p = parseParams(parts);
    float px = getF(p, "px", 0);
    float py = getF(p, "py", 0);
    float pz = getF(p, "pz", 0);
    float[] geoXY = applyGeoXY(p, px, py); // optional geo:1 - px,py read as lon,lat when set
    px = geoXY[0];
    py = geoXY[1];
    float pt = getF(p, "pt", 1);
    float rx = getF(p, "rx", 0);
    float ry = getF(p, "ry", 0);
    float rz = getF(p, "rz", 0);
    float rt = getF(p, "rt", 5);
    float a = getF(p, "a", 60);
    int t = getI(p, "t", 1);
    if (a != 0) {
        allCameras.create(px, py, pz, pt, rx, ry, rz, rt, a, t);
        view_changed();
    }
    }
    else {
    hint = "Camera px=? py=? pz=? pt=? rx=? ry=? rz=? rt=? a=? t=?";
    UI_setTo_Create_Camera();
    }
    return hint;
}

String __POLYLINE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    int m = 7;
    int tes = 0;
    int lyr = 0;
    int vsb = 1;
    int wgt = 0;
    int clz = 0;
    boolean geo = false;
    float[][] points = new float [0][3];
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("m")) m = int(parameters[1]);
        else if (low_case.equals("tes")) tes = int(parameters[1]);
        else if (low_case.equals("lyr")) lyr = int(parameters[1]);
        else if (low_case.equals("vsb")) vsb = int(parameters[1]);
        else if (low_case.equals("wgt")) wgt = int(parameters[1]);
        else if (low_case.equals("clz")) clz = int(parameters[1]);
        else if (low_case.equals("geo")) geo = (int(parameters[1]) == 1);
        }
        else {
        String[] xyz = split(parts[q], ",");
        if (xyz.length > 2) {
            float[][] newPoint = {{float(xyz[0]), float(xyz[1]), float(xyz[2])}};
            points = (float[][]) concat(points, newPoint);
        }
        }
    }
    points = applyGeoPoints(geo, points); // optional geo:1 - every point's x,y read as lon,lat
    if (points.length > 1) {
        allPolylines.add_Polyline(m, tes, lyr, vsb, wgt, clz, points);
        view_changed();
    }
    }
    else {
    hint = "Polyline m=? tes=? lyr=? xtr=? wgt=? clz=? geo=? x1,y1,z1 x2,y2,z2 etc.";
    UI_setTo_Create_Polyline();
    }
    return hint;
}

// Same point-list/key:value syntax as __POLYLINE__ above, but the
// resulting polyline is drawn as a Catmull-Rom/cardinal spline running
// through every point instead of straight segments - see
// Polylines.add_Spline()/draw()'s CURVE_SPLINE branch. wgt means
// tension here (0 = plain Catmull-Rom, positive flattens the curve,
// negative exaggerates it), not the directional bulge it is for a
// plain Polyline.
String __SPLINE__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    int m = 7;
    int tes = 0;
    int lyr = 0;
    int vsb = 1;
    int wgt = 0;
    int clz = 0;
    boolean geo = false;
    float[][] points = new float [0][3];
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("m")) m = int(parameters[1]);
        else if (low_case.equals("tes")) tes = int(parameters[1]);
        else if (low_case.equals("lyr")) lyr = int(parameters[1]);
        else if (low_case.equals("vsb")) vsb = int(parameters[1]);
        else if (low_case.equals("wgt")) wgt = int(parameters[1]);
        else if (low_case.equals("clz")) clz = int(parameters[1]);
        else if (low_case.equals("geo")) geo = (int(parameters[1]) == 1);
        }
        else {
        String[] xyz = split(parts[q], ",");
        if (xyz.length > 2) {
            float[][] newPoint = {{float(xyz[0]), float(xyz[1]), float(xyz[2])}};
            points = (float[][]) concat(points, newPoint);
        }
        }
    }
    points = applyGeoPoints(geo, points); // optional geo:1 - every point's x,y read as lon,lat
    if (points.length > 1) {
        allPolylines.add_Spline(m, tes, lyr, vsb, wgt, clz, points);
        view_changed();
    }
    }
    else {
    hint = "Spline m=? tes=? lyr=? xtr=? wgt=? clz=? geo=? x1,y1,z1 x2,y2,z2 etc. (wgt is tension: 0=normal, +flattens, -exaggerates)";
    UI_setTo_Create_Spline();
    }
    return hint;
}

String __ARC__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    int m = 7;
    int deg = 6;
    int tes = 0;
    int lyr = 0;
    int vsb = 1;
    int wgt = 0;
    int clz = 1;
    float x = 0;
    float y = 0;
    float z = 0;
    float r = 0;
    float rot = 0;
    float ang = 360; // complete circle
    boolean geo = false;
    for (int q = 1; q < parts.length; q++) {
        String[] parameters = split(parts[q], ':');
        if (parameters.length > 1) {
        String low_case = parameters[0].toLowerCase();
                if (low_case.equals("m")) m = int(parameters[1]);
        else if (low_case.equals("tes")) tes = int(parameters[1]);
        else if (low_case.equals("lyr")) lyr = int(parameters[1]);
        else if (low_case.equals("vsb")) vsb = int(parameters[1]);
        else if (low_case.equals("wgt")) wgt = int(parameters[1]);
        else if (low_case.equals("clz")) clz = int(parameters[1]);
        else if (low_case.equals("x")) x = float(parameters[1]);
        else if (low_case.equals("y")) y = float(parameters[1]);
        else if (low_case.equals("z")) z = float(parameters[1]);
        else if (low_case.equals("r")) r = float(parameters[1]);
        else if (low_case.equals("rot")) rot = float(parameters[1]);
        else if (low_case.equals("ang")) ang = float(parameters[1]);
        else if (low_case.equals("deg")) deg = int(parameters[1]);
        else if (low_case.equals("geo")) geo = (int(parameters[1]) == 1);
        }
    }
    if (geo) { // optional geo:1 - x,y read as lon,lat
        float[] geoXY = funcs.convert_lonlat2XY((float) locationLongitude, (float) locationLatitude, x, y);
        x = geoXY[0];
        y = geoXY[1];
    }
    if ((r != 0) && (deg > 2)) {
        allPolylines.add_Arc(m, tes, lyr, vsb, wgt, clz, x, y, z, r, deg, rot, ang);
        view_changed();
    }
    }
    else {
    hint = "Arc m=? tes=? lyr=? xtr=? wgt=? clz=? x=? y=? z=? r=? deg=? rot=? ang=?";
    UI_setTo_Create_Arc();
    }
    return hint;
}

String __PIVOT__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    for (int q = 1; q < parts.length; q++) {
        String low_case = parts[q].toLowerCase();
            if (low_case.equals("minx")) UI_setTo_View_PivotX(-1);
        else if (low_case.equals("midx")) UI_setTo_View_PivotX(0);
        else if (low_case.equals("maxx")) UI_setTo_View_PivotX(1);
        else if (low_case.equals("miny")) UI_setTo_View_PivotY(-1);
        else if (low_case.equals("midy")) UI_setTo_View_PivotY(0);
        else if (low_case.equals("maxy")) UI_setTo_View_PivotY(1);
        else if (low_case.equals("minz")) UI_setTo_View_PivotZ(-1);
        else if (low_case.equals("midz")) UI_setTo_View_PivotZ(0);
        else if (low_case.equals("maxz")) UI_setTo_View_PivotZ(1);
    }
    view_changed();
    }
    else {
    hint = "PIVOT minX midY maxZ or other variations";
    }
    return hint;
}

String __VERTEX$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Vertices_to_Groups();
    view_changed();
    return hint;
}

String __FACE$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Faces_to_Groups();
    view_changed();
    return hint;
}

String __GROUP$FACE__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Faces();
    view_changed();
    return hint;
}

String __POLYLINE$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Polylines_to_Groups();
    view_changed();
    return hint;
}

String __GROUP$POLYLINE__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Polylines();
    view_changed();
    return hint;
}

String __POLYLINE$VERTEX__ (String[] parts) {
    String hint = "";
    Select3D.convert_Polylines_to_Vertices();
    view_changed();
    return hint;
}

String __VERTEX$POLYLINE__ (String[] parts) {
    String hint = "";
    Select3D.convert_Vertices_to_Polylines();
    view_changed();
    return hint;
}

String __GROUP$VERTEX__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Vertices();
    view_changed();
    return hint;
}

String __FACE$VERTEX__ (String[] parts) {
    String hint = "";
    Select3D.convert_Faces_to_Vertices();
    view_changed();
    return hint;
}

String __VERTEX$FACE__ (String[] parts) {
    String hint = "";
    Select3D.convert_Vertices_to_Faces();
    view_changed();
    return hint;
}

String __SOLID$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Solids_to_Groups();
    view_changed();
    return hint;
}

String __GROUP$SOLID__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Solids();
    view_changed();
    return hint;
}

String __2D$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Model2Ds_to_Groups();
    view_changed();
    return hint;
}

String __GROUP$2D__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Model2Ds();
    view_changed();
    return hint;
}

String __1D$GROUP__ (String[] parts) {
    String hint = "";
    Select3D.convert_Model1Ds_to_Groups();
    view_changed();
    return hint;
}

String __GROUP$1D__ (String[] parts) {
    String hint = "";
    Select3D.convert_Groups_to_Model1Ds();
    view_changed();
    return hint;
}

String __DISTZ__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Truck(0);
    return hint;
}

String __DISTC__ (String[] parts) {
    String hint = "";
    UI_setTo_View_CameraDistance(0);
    return hint;
}

String __DISTP__ (String[] parts) {
    String hint = "";
    UI_setTo_View_DistMouseXY(0);
    return hint;
}

String __SIZEALL__ (String[] parts) {
    String hint = "";
    UI_setTo_View_AllModelSize();
    return hint;
}

String __SIZESKY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_SkydomeSize();
    return hint;
}

String __SIZE3D__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DModelSize();
    return hint;
}

String __ALLVIEWPORTS__ (String[] parts) {
    String hint = "";
    UI_setTo_Viewport(0);
    return hint;
}

String __ENLARGE3D__ (String[] parts) {
    String hint = "";
    UI_setTo_Viewport(1);
    return hint;
}

String __LOOKORG__ (String[] parts) {
    String hint = "";
    UI_setTo_View_LookAtOrigin(0);
    return hint;
}

String __LOOKDIR__ (String[] parts) {
    String hint = "";
    UI_setTo_View_LookAtDirection(0);
    return hint;
}

String __LOOKSEL__ (String[] parts) {
    String hint = "";
    UI_setTo_View_LookAtSelection(0);
    return hint;
}

String __TRUCKZ__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Truck(0);
    return hint;
}

String __TRUCKX__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Truck(1);
    return hint;
}

String __TRUCKY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Truck(2);
    return hint;
}

String __TARGETROLL__ (String[] parts) {
    String hint = "";
    UI_setTo_View_TargetRoll(0);
    return hint;
}

String __TARGETROLLZ__ (String[] parts) {
    String hint = "";
    UI_setTo_View_TargetRoll(1);
    return hint;
}

String __TARGETROLLXY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_TargetRoll(2);
    return hint;
}

String __CAMERAROLL__ (String[] parts) {
    String hint = "";
    UI_setTo_View_CameraRoll(0);
    return hint;
}

String __CAMERAROLLZ__ (String[] parts) {
    String hint = "";
    UI_setTo_View_CameraRoll(1);
    return hint;
}

String __CAMERAROLLXY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_CameraRoll(2);
    return hint;
}

String __ORBIT__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Orbit(0);
    return hint;
}

String __ORBITZ__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Orbit(1);
    return hint;
}

String __ORBITXY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Orbit(2);
    return hint;
}

String __LANDORBIT__ (String[] parts) {
    String hint = "";
    UI_setTo_View_TerrainOrbit(0);
    return hint;
}

String __PAN__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Pan(0);
    return hint;
}

String __PANX__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Pan(1);
    return hint;
}

String __PANY__ (String[] parts) {
    String hint = "";
    UI_setTo_View_Pan(2);
    return hint;
}

String __ZOOM__ (String[] parts) {
    String hint = "";
    UI_setTo_View_ZOOM(0);
    return hint;
}

String __NORMALZOOM__ (String[] parts) {
    String hint = "";
    UI_setTo_View_ZOOM(1);
    return hint;
}

String __ORTHOGRAPHIC__ (String[] parts) {
    String hint = "";
    UI_setTo_View_ProjectionType(0);
    return hint;
}

String __PERSPECTIVE__ (String[] parts) {
    String hint = "";
    UI_setTo_View_ProjectionType(1);
    return hint;
}

String __TOP__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(0);
    return hint;
}

String __FRONT__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(1);
    return hint;
}

String __LEFT__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(2);
    return hint;
}

String __BACK__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(3);
    return hint;
}

String __RIGHT__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(4);
    return hint;
}

String __BOTTOM__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(5);
    return hint;
}

String __SW__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(6);
    return hint;
}

String __SE__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(7);
    return hint;
}

String __NE__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(8);
    return hint;
}

String __NW__ (String[] parts) {
    String hint = "";
    UI_setTo_View_3DViewPoint(9);
    return hint;
}

String __SHADE_WIRE__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Surface_Wire;
    allFaces.displayEdges = true; //<<<<<<<<<<<<<<<
    view_changed();
    return hint;
}

String __SHADE_WHITE__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Surface_White;
    view_changed();
    return hint;
}

String __SHADE_MATERIALS__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Surface_Materials;
    view_changed();
    return hint;
}

String __SHADE_GLOBAL__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Global_Solar;
    GlobalSolar_rebuild_array = true;
    regenerate_desired_bakings();
    view_changed();
    return hint;
}

String __SHADE_REAL__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Vertex_Solar;
    VertexSolar_rebuild_array = true;
    GlobalSolar_rebuild_array = true; // also update global to render the sky
    regenerate_desired_bakings();
    view_changed();
    return hint;
}

String __SHADE_SOLID__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Vertex_Solid;
    view_changed();
    return hint;
}

String __SHADE_ELEVATION__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Vertex_Elevation;
    view_changed();
    return hint;
}

String __SHADE_AREA__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Face_Area;
    view_changed();
    return hint;
}

String __SHADE_PHASE_RATIO__ (String[] parts) {
    String hint = "";
    WIN3D.shadingMode = SHADE.Face_PhaseRatio;
    view_changed();
    return hint;
}

String __SHADE_PHASE_RATIO_OVERLAY__ (String[] parts) { // same per-face coloring as SHADE.PHASERATIO above, just painted onto the original, un-shrunk polygon instead of the true as-built one - shade.pde's own SHADE.Face_PhaseRatioOverlay comment
    String hint = "";
    WIN3D.shadingMode = SHADE.Face_PhaseRatioOverlay;
    view_changed();
    return hint;
}

String __SHADE_VIEWPORT__ (String[] parts) {
    String hint = "";
    ShadeViewport();
    return hint;
}

String __UNSHADE_VIEWPORT__ (String[] parts) {
    String hint = "";
    // dismissShading() (shadeViewport3D.pde) - the same call the "Unshade
    // Viewport" action (actions.pde) and the main Esc cascade
    // (solarchvision_bim.pde) both make - already forces its own repaint
    // (view_changed()), so there's nothing else to do here.
    dismissShading();
    return hint;
}

String __PREBAKE_VIEWPORT__ (String[] parts) {
    String hint = "";
    preBakeViewport();
    return hint;
}

// All 4 of these capture STATION's lon/lat BEFORE moving it, so that -
// right after the move - reloadClimateDataIfStationMovedAway()
// (updateStation.pde) can tell how far the station actually moved, and
// only re-derive/reload Climate Typical Year/Ensemble Forecast data when
// that move is big enough to matter (that function's own comment on why
// it isn't simply unconditional).
String __SETLONLAT__ (String[] parts) {
    String hint = "";
    if (parts.length > 2) {
    float oldLon = ((float) STATION.getLongitude());
    float oldLat = ((float) STATION.getLatitude());
    STATION.setLatitude(Double.parseDouble(parts[2]));
    STATION.setLongitude(Double.parseDouble(parts[1]));
    update_station(0);
    reloadClimateDataIfStationMovedAway(oldLon, oldLat);
    }
    else {
    hint = "SetLonLat ? ?";
    }
    return hint;
}

String __SETLATLON__ (String[] parts) {
    String hint = "";
    if (parts.length > 2) {
    float oldLon = ((float) STATION.getLongitude());
    float oldLat = ((float) STATION.getLatitude());
    STATION.setLatitude(Double.parseDouble(parts[1]));
    STATION.setLongitude(Double.parseDouble(parts[2]));
    update_station(0);
    reloadClimateDataIfStationMovedAway(oldLon, oldLat);
    }
    else {
    hint = "SetLatLon ? ?";
    }
    return hint;
}

// Jumps the site reference back to a position already recorded in
// allGeoRefs (geoReferences.pde) by its id, instead of re-typing its
// exact lon/lat - useful switching between a handful of known spots
// (a metro station, a landmark) in the same session. Just resolves
// the id to its stored lon/lat and hands off to __SETLATLON__, so
// everything that already follows from a move - STATION, terrain
// textures, viewport, climate reload - happens exactly as it would
// for a typed-out SetLatLon. Jumping back to the id that's already
// current is a harmless no-op all the way down: __SETLATLON__ always
// runs, but update_station(0)/reloadClimateDataIfStationMovedAway()
// see no real change.
String __GOTOGEOREF__ (String[] parts) {
    String hint = "";
    HashMap<String,String> p = parseParams(parts);
    if (!p.containsKey("ref")) {
    hint = "GotoGeoRef ref=?";
    return hint;
    }
    int id = getI(p, "ref", 0);
    if ((id < 1) || (id > allGeoRefs.num)) {
    hint = "GotoGeoRef: no reference #" + id + " recorded yet (" + allGeoRefs.num + " recorded so far)";
    return hint;
    }
    float lon = allGeoRefs.getLon(id);
    float lat = allGeoRefs.getLat(id);
    return __SETLATLON__(new String[] { "SETLATLON", "" + lat, "" + lon });
}

String __SETLON__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float oldLon = ((float) STATION.getLongitude());
    float oldLat = ((float) STATION.getLatitude());
    STATION.setLongitude(Double.parseDouble(parts[1]));
    update_station(0);
    reloadClimateDataIfStationMovedAway(oldLon, oldLat);
    }
    else {
    hint = "SetLon ?";
    }
    return hint;
}

String __SETLAT__ (String[] parts) {
    String hint = "";
    if (parts.length > 1) {
    float oldLon = ((float) STATION.getLongitude());
    float oldLat = ((float) STATION.getLatitude());
    STATION.setLatitude(Double.parseDouble(parts[1]));
    update_station(0);
    reloadClimateDataIfStationMovedAway(oldLon, oldLat);
    }
    else {
    hint = "SetLat ?";
    }
    return hint;
}

// Returns the first whitespace-delimited token of s (s is assumed to
// have no leading whitespace of its own - every caller here only ever
// passes something sanitizeScriptLine() already stripTrailing()/
// stripLeading()'d, or this function's own "rest" output, which already
// skipped past any separating whitespace below), or null if s is empty.
String extraParamsFirstToken (String s) {
  if (s == null) return null;
  int i = 0;
  while (i < s.length() && Character.isWhitespace(s.charAt(i))) i++;
  int start = i;
  while (i < s.length() && !Character.isWhitespace(s.charAt(i))) i++;
  if (i == start) return null;
  return s.substring(start, i);
}

// Everything in s AFTER its first whitespace-delimited token and the
// single run of whitespace separating it from what follows - verbatim,
// no further trimming or collapsing of whatever comes after that. Returns
// null when s has no second token at all (nothing follows the first
// token, not even whitespace to trim away), so a caller can tell
// "nothing after the key" apart from "an empty string value" (which
// would come back as "" instead, e.g. from a value of ""). This is the
// one place EXTRAPARAMS.SET's own untokenized raw line is split - see
// its own comment in runScript.pde for why it bypasses tokenizeScriptLine
// entirely rather than reusing its `parts` array.
String extraParamsRestAfterFirstToken (String s) {
  if (s == null) return null;
  int i = 0;
  while (i < s.length() && Character.isWhitespace(s.charAt(i))) i++;
  while (i < s.length() && !Character.isWhitespace(s.charAt(i))) i++; // skip first token
  int afterToken = i;
  while (i < s.length() && Character.isWhitespace(s.charAt(i))) i++; // skip separating whitespace
  if (afterToken == s.length()) return null; // nothing after the first token at all
  return s.substring(i);
}

// EXTRAPARAMS.SET <key> <value> - upserts, on whatever single entity
// Select3D currently has selected (extraParamsSelection.pde), the given
// dotted-path key (extraParamsPath.pde) to the given value. Dispatched
// with the line's own raw (sanitized, but NOT tokenizeScriptLine()'d)
// text - see runScript.pde's switch-case comment - so a value can
// contain quotes, spaces, braces, or a JSON "\n" escape without any of
// it being stripped or collapsed before this ever sees it. The actual
// write wraps in beginScene3DChange()/endScene3DChange() like every
// other mutating command here, so Ctrl+Z undoes it the same as any
// other edit - this one previously didn't, which is also why
// EXTRAPARAMS.REMOVE (below) and PARENT_EXTRA_PARAMS's own three tabs
// (uiRollout.pde) write through setExtraParamsObjectForSelection() the
// same, now-wrapped way.
String __EXTRAPARAMS_SET__ (String lineSTR) {
    String hint = "";
    String usage = "EXTRAPARAMS.SET <key> <value>";

    String afterCommand = extraParamsRestAfterFirstToken(lineSTR); // drops "EXTRAPARAMS.SET" itself
    String key = extraParamsFirstToken(afterCommand);
    String value = extraParamsRestAfterFirstToken(afterCommand);
    if (key == null || value == null) {
    hint = usage;
    return hint;
    }

    ExtraParamsSelectionTarget target = currentExtraParamsSelection();
    if (target == null) {
    hint = usage + " (exactly one item must be selected)";
    return hint;
    }

    JSONObject obj = getExtraParamsObjectForSelection(target);
    extraParamsSetAtPath(obj, key, value);
    beginScene3DChange();
    setExtraParamsObjectForSelection(target, obj);
    endScene3DChange();
    UI_rollout.revise();

    return hint;
}

// EXTRAPARAMS.REMOVE <key> - removes the dotted-path key (no value
// argument, so this - unlike EXTRAPARAMS.SET above - dispatches through
// the ordinary tokenized `parts` array every other command already uses;
// a path never contains quotes/spaces/"=" that tokenizeScriptLine()
// would need to be bypassed for).
String __EXTRAPARAMS_REMOVE__ (String[] parts) {
    String hint = "";
    String usage = "EXTRAPARAMS.REMOVE <key>";

    if (parts.length < 2) {
    hint = usage;
    return hint;
    }

    ExtraParamsSelectionTarget target = currentExtraParamsSelection();
    if (target == null) {
    hint = usage + " (exactly one item must be selected)";
    return hint;
    }

    JSONObject obj = getExtraParamsObjectForSelection(target);
    if (extraParamsRemoveAtPath(obj, parts[1])) {
    beginScene3DChange();
    setExtraParamsObjectForSelection(target, obj);
    endScene3DChange();
    UI_rollout.revise();
    }

    return hint;
}

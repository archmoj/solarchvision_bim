// grib2_solarchvision's own "param" ids (discipline|category|number|surface)
// that map cleanly onto exactly one of this app's own LAYER_ constants -
// phase 1's whole param set, grounded in the real CI artifact's <head>
// (2026120500_Toronto_all-models.xml): Temperature, Relative Humidity,
// Wind Direction, Wind Speed and Total Precipitation each appear under a
// single id. Pressure doesn't - "0|3|1|101" (Pressure Reduced to MSL) and
// "0|3|198|101" (MSLP (MAPS System Reduction)) could both plausibly feed
// LAYER_pressure - and Total Cloud Cover appears under three different
// ids ("0|6|1|1"/"0|6|1|10"/"0|6|1|200", presumably different vertical
// layers) that could all plausibly feed LAYER_cloudcover. Per the phase-1
// design decision, both stay unmapped (returns null below) rather than
// guessing which id is "the" one - same treatment as any id not listed
// here at all (U/V wind components included, since this app's own
// allLayers has no matching U/V layer to put them in). Returns null for
// anything not one of the 5 clean matches.
LAYER _gribParamLayer (String paramId) {
  if (paramId.equals("0|0|0|103")) return LAYER_drybulb;      // Temperature (C)
  if (paramId.equals("0|1|1|103")) return LAYER_relhum;       // Relative Humidity (%)
  if (paramId.equals("0|2|0|103")) return LAYER_winddir;      // Wind Direction (true deg)
  if (paramId.equals("0|2|1|103")) return LAYER_windspd;      // Wind Speed (m/s)
  if (paramId.equals("0|1|8|1"))   return LAYER_precipitation; // Total Precipitation (kg/m^2)

  // The 5 checks below match discipline|category|number only (not the 4th,
  // surface-type component the 5 checks above do) - unlike those, these
  // param ids are unconfirmed against a real decoded file (see
  // layers.pde's own comment on LAYER_rainrate etc. and the matching
  // caveat on the vendor side, vendor/grib2_solarchvision's App.java). The
  // surface type these report at (surface vs. a specified height) isn't
  // something I could verify here, so matching loosely on the numeric
  // triple alone - rather than guessing a 4th component and silently
  // failing to match if it's wrong - is the safer bet until a real export
  // confirms it.
  if (paramId.startsWith("0|1|65|"))  return LAYER_rainrate;         // Rain Precipitation Rate (kg/m^2/s)
  if (paramId.startsWith("0|1|66|"))  return LAYER_snowrate;         // Snow Precipitation Rate (kg/m^2/s)
  if (paramId.startsWith("0|1|67|"))  return LAYER_freezingrainrate; // Freezing Rain Precipitation Rate (kg/m^2/s)
  if (paramId.startsWith("0|1|68|"))  return LAYER_icepelletsrate;   // Ice Pellets Precipitation Rate (kg/m^2/s)
  if (paramId.startsWith("0|19|0|"))  return LAYER_visibility;       // Visibility (m)

  return null;
}

// grib2_solarchvision reports Wind Speed in m/s (its <head> declares
// unit="m s-1") but LAYER_windspd's own declared unit is km/h (layers.pde) -
// the one unit mismatch among the 5 mappings above (Temperature's C vs
// LAYER_drybulb's degC is the same scale; Relative Humidity's % and Wind
// Direction's true-bearing degrees both match their LAYER_ units
// directly; Total Precipitation's kg/m^2 is numerically identical to mm
// of water depth, LAYER_precipitation's own unit, for the standard
// 1000 kg/m^3 water density assumption). The 4 precipitation-rate-by-type
// layers and Visibility keep their raw kg/m^2/s and m straight through too
// (LAYER_rainrate etc./LAYER_visibility's own units in layers.pde are
// deliberately the same GRIB2-native ones, not converted). Everything else
// passes through unconverted.
float _gribParamToLayerUnits (LAYER layer, float rawValue) {
  if (layer == LAYER_windspd) return rawValue * 3.6; // m/s -> km/h
  return rawValue;
}

// Loader for grib2_solarchvision's exported XML ("Collection of Forecasts"),
// called from useCollectionOfForecasts() below (itself reached from
// actions.pde's "Use Collection of Forecasts <filename>" console action and
// from loadProject.pde's own gribForecastShouldLoad reload).
//
// Deliberately does NOT reallocate ensembleForecastValues/Flags the way
// update_NAEFS() does for itself (new float[24][366][allLayers.length]
// [...]) - that would silently wipe out whatever NAEFS (or an earlier
// "Use Collection of Forecasts" call) already put in the SAME shared
// array. Instead this GROWS the array's last (member) axis by exactly as
// many new (model_id, member) slots as this file's own ring0 samples
// need, copying forward whatever was already there, and appends the new
// data starting at the first free k - "first come, first served" per the
// phase-1 design decision, since there's no per-domain reserved range and
// no k->(domain, member) legend yet (both explicitly deferred). A second
// load of the SAME file appends a second, duplicate set of slots rather
// than replacing the first - a known phase-1 limitation, not yet solved.
//
// Scope, per the phase-1 design decisions: ring0 samples only (dist_ring
// == "0" - ring1/ring2's extra neighbour samples are read by nothing
// here), every domain/member the file has (no per-domain picking),
// whatever run/step/window the export was configured with (not re-chosen
// here), and only the 5 unambiguous param-id matches above - everything
// else (ambiguous ids, categorical data) is simply skipped.
void load_gribForecast (String filename) {
  boolean continue_process = true;

  XML FileALL = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");

  try {
    FileALL = loadXML(filename);
  }
  catch (Exception e) {
    println("Can't read:", filename);
    continue_process = false;
  }

  if (!continue_process) return;

  XML bodyXML = FileALL.getChild("body");
  if (bodyXML == null) {
    println("load_gribForecast: no <body> element in:", filename);
    return;
  }

  XML[] samples = bodyXML.getChildren("sample");

  // Pass 1: discover every distinct (model_id[, member]) combination
  // among this file's own ring0 samples, in first-seen order, and assign
  // each the next free k - regardless of param, so a domain/member with
  // no recognized-param ring0 sample still reserves its slot rather than
  // silently vanishing from the member axis.
  LinkedHashMap<String, Integer> memberSlot = new LinkedHashMap<String, Integer>();
  int existingCount = (ensembleForecastValues == null) ? 0 : ensembleForecastValues[0][0][0].length;
  int nextK = existingCount;

  for (int s = 0; s < samples.length; s++) {
    if (!samples[s].getString("dist_ring").equals("0")) continue;

    String modelId = samples[s].getString("model_id");
    String member = samples[s].getString("member"); // null for deterministic domains
    String key = modelId + ((member == null) ? "" : ("#" + member));

    if (!memberSlot.containsKey(key)) {
      memberSlot.put(key, nextK);
      nextK++;
    }
  }

  int newCount = nextK;

  // Grow the shared arrays to newCount members, copying forward every
  // existing [0, existingCount) slot (NAEFS's own, and/or an earlier
  // "Use Collection of Forecasts" call's) exactly as-is, and defaulting
  // the newly-added [existingCount, newCount) slots the same way
  // update_NAEFS() defaults a freshly-allocated array.
  float[][][][] grownValues = new float [24][366][allLayers.length][newCount];
  boolean[][][][] grownFlags = new boolean [24][366][allLayers.length][newCount];

  for (int i = 0; i < 24; i++) {
    for (int j = 0; j < 366; j++) {
      for (int l = 0; l < allLayers.length; l++) {
        for (int k = 0; k < newCount; k++) {
          if (k < existingCount) {
            grownValues[i][j][l][k] = ensembleForecastValues[i][j][l][k];
            grownFlags[i][j][l][k] = ensembleForecastFlags[i][j][l][k];
          } else {
            grownValues[i][j][l][k] = FLOAT_undefined;
            grownFlags[i][j][l][k] = false;
          }
        }
      }
    }
  }

  ensembleForecastValues = grownValues;
  ensembleForecastFlags = grownFlags;
  ensembleForecastStart = 1;
  ensembleForecastEnd = newCount;

  // Pass 2: fill in every ring0 sample whose param maps onto a LAYER_ -
  // same valid_time -> (now_i, now_j) conversion load_NAEFS() uses for
  // itself (loadNAEFS.pde), including the same local-timezone shift.
  for (int s = 0; s < samples.length; s++) {
    if (!samples[s].getString("dist_ring").equals("0")) continue;

    String paramId = samples[s].getString("param");
    LAYER layer = _gribParamLayer(paramId);
    if (layer == null) continue;

    String modelId = samples[s].getString("model_id");
    String member = samples[s].getString("member");
    String key = modelId + ((member == null) ? "" : ("#" + member));
    int k = memberSlot.get(key);

    String validTime = samples[s].getString("valid_time");
    int THE_MONTH = int(validTime.substring(4, 6));
    int THE_DAY = int(validTime.substring(6, 8));
    int THE_HOUR = int(validTime.substring(8));

    int now_i = THE_HOUR;
    int now_j = TIME.convert2Date(THE_MONTH, THE_DAY);

    now_i -= int(-STATION.getTimezoneLongitude() / 15);
    if (now_i < 0) {
      now_i += 24;
      now_j -= 1;
      if (now_j < 0) now_j += 366;
    }

    float value = Float.valueOf(samples[s].getContent());
    value = _gribParamToLayerUnits(layer, value);

    ensembleForecastValues[now_i][now_j][layer.id][k] = value;
  }

  // Same shared post-processing pipeline update_NAEFS() runs for NAEFS's
  // own data - dataID_ensembleForecast is the SAME id both sources set
  // currentDataSource to (useCollectionOfForecasts(), loadGribForecast.pde,
  // below), so every one of these already works against this data
  // unchanged.
  setDataFlags(dataID_ensembleForecast);
  postProcess_fillGaps(dataID_ensembleForecast);
  if (climateBasedSolarForecast == 1) {
    postProcess_climaticSolarForecast();
  }
  else {
    postProcess_solarsUsingCloud(dataID_ensembleForecast);
  }
  postProcess_solarEffects(dataID_ensembleForecast);
  postProcess_developDATA(dataID_ensembleForecast);

  sampleMemberStart = ensembleForecastStart;
  sampleMemberEnd = ensembleForecastEnd;
}

// Shared by both entry points to "Use Collection of Forecasts" (actions.pde's
// own putAction, for console/RUN=; _fileSelected_UseCollectionOfForecasts(),
// fileSelected.pde, for the menu's file-open dialog) - same currentDataSource/
// STUDY.daysMergedCount/flag/revise() shape "Use NAEFS Forecast" uses for
// itself, just with an explicit filename in place of NAEFS's own
// derive-the-path-from-TIME logic.
void useCollectionOfForecasts(String filename) {
  currentDataSource = dataID_ensembleForecast;
  STUDY.daysMergedCount = 1;

  gribForecastShouldLoad = true;
  gribForecastFilename = filename;
  load_gribForecast(filename);

  WIN3D.revise();
  STUDY.revise();
  UI_rollout.revise();
  UI_caseBar.revise();
}

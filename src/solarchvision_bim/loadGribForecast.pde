// grib2_solarchvision's own "param" ids (discipline|category|number|surface)
// that map cleanly onto exactly one of this app's own LAYER_ constants -
// phase 1's whole param set, grounded in the real CI artifact's <head>
// (2026120500_Toronto_all-models.xml): Temperature, Relative Humidity,
// Wind Direction, Wind Speed and Total Precipitation each appear under a
// single id. Pressure doesn't - "0|3|1|101" (Pressure Reduced to MSL) and
// "0|3|198|101" (MSLP (MAPS System Reduction)) could both plausibly feed
// LAYER_pressure, and stay unmapped (returns null below) rather than
// guessing which id is "the" one - same treatment as any id not listed
// here at all (U/V wind components included, since this app's own
// allLayers has no matching U/V layer to put them in).
//
// Total Cloud Cover was in the same boat until a real multi-model export
// (the 2027-01-01 00Z TORONTO_PEARSON_INTL_ON_CA all-models.xml a user
// attached while diagnosing why "Use Collection of Forecasts" showed no
// solar-effects/temperature graphs) showed it isn't actually ambiguous:
// each of the three ids is used by a disjoint set of models, never more
// than one id per model, and every one of them reports a plain 0-100
// value under the declared "%" unit -
//   0|6|1|1   (surface 1,   "Ground or water surface"):        GDPS, HRDPS, RDPS
//   0|6|1|200 (surface 200, NCEP's legacy "entire atmosphere"): GEPS, REPS, RRFS
//   0|6|1|10  (surface 10,  "entire atmosphere, single layer"): GFS, HRRR
// i.e. this is the same physical quantity (Total Cloud Cover), just filed
// under a different GRIB2 surface-type code per originating center/model
// family - not three competing candidates for one slot. Previously, with
// none of these mapped, LAYER_cloudcover stayed undefined for every
// sample loaded this way, which meant postProcess_solarsUsingCloud()
// (postProcessSolarsUsingCloud.pde) could never compute direct/diffuse/
// global radiation for this data source either (it only does so `if
// (is_defined(CL))`) - solar-effects graphs had nothing to plot even once
// filter.pde's own "All scenarios" gate was fixed to stop discarding
// every sample outright.
LAYER _gribParamLayer (String paramId) {
  if (paramId.equals("0|0|0|103")) return LAYER_drybulb;      // Temperature (C)
  if (paramId.equals("0|1|1|103")) return LAYER_relhum;       // Relative Humidity (%)
  if (paramId.equals("0|2|0|103")) return LAYER_winddir;      // Wind Direction (true deg)
  if (paramId.equals("0|2|1|103")) return LAYER_windspd;      // Wind Speed (m/s)
  if (paramId.equals("0|1|8|1"))   return LAYER_precipitation; // Total Precipitation (kg/m^2)
  if (paramId.equals("0|6|1|1"))   return LAYER_cloudcover;    // Total Cloud Cover (%) - GDPS/HRDPS/RDPS
  if (paramId.equals("0|6|1|200")) return LAYER_cloudcover;    // Total Cloud Cover (%) - GEPS/REPS/RRFS
  if (paramId.equals("0|6|1|10"))  return LAYER_cloudcover;    // Total Cloud Cover (%) - GFS/HRRR

  // Rain/freezing-rain/ice-pellets accumulation (LAYER_rainaccum,
  // LAYER_freezingrainaccum, LAYER_icepelletsaccum) have no mapping here
  // at all, deliberately. A live MSC Datamart listing (2026-12-06)
  // confirmed the files themselves are real and download correctly - CMC
  // publishes "Rain-Accum3h"/"FreezingRain-Accum3h"/"IcePellets-Accum3h"
  // on GDPS/RDPS and "WEARN-Accum1h"/"WEAFR-Accum1h"/"WEAPE-Accum1h" on
  // HRDPS (see vendor App.java) - but unlike the standard WMO table's
  // numbered categorical flags (33-36/192-195) or rate fields (65-68),
  // there is no published standard discipline|category|number for an
  // "accumulated rain/freezing-rain/ice-pellets depth" parameter. These
  // are almost certainly CMC-local table entries, and guessing a number
  // without a real decoded file to check it against would repeat the
  // exact mistake the rate fields already made once. So for now: the
  // grib2_solarchvision side will download and decode these fields, but
  // solarchvision_bim won't recognize whatever paramId they come back
  // under until a real CI run reports it - at which point a line can be
  // added here with confidence instead of a guess.
  //
  // Snow accumulation (LAYER_snowaccum) is the one exception, matched
  // loosely on the numeric triple alone (not the 4th surface-type
  // component) for the same reason given above this block for the old
  // rate fields: NOAA's WEASD ("Water Equivalent of Accumulated Snow
  // Depth") is a real, confirmed, standard field at 0|1|13 - a strong,
  // specific, physically-identical candidate for what CMC's own
  // "Snow-Accum3h"/"WEASN-Accum1h" would decode to as well, but still a
  // guess for the CMC side specifically until a real export confirms it.
  if (paramId.startsWith("0|1|13|"))  return LAYER_snowaccum;        // Water Equiv. of Accum. Snow Depth (kg/m^2)
  if (paramId.startsWith("0|19|0|"))  return LAYER_visibility;       // Visibility (m)

  return null;
}

// grib2_solarchvision reports Wind Speed in m/s (its <head> declares
// unit="m s-1") but LAYER_windspd's own declared unit is km/h (layers.pde) -
// one of two unit mismatches among the mappings above (Temperature's C vs
// LAYER_drybulb's degC is the same scale; Relative Humidity's % and Wind
// Direction's true-bearing degrees both match their LAYER_ units
// directly; Total Precipitation's kg/m^2 is numerically identical to mm
// of water depth, LAYER_precipitation's own unit, for the standard
// 1000 kg/m^3 water density assumption). LAYER_snowaccum's raw kg/m^2 is
// the same numerically-identical-to-mm case as LAYER_precipitation, and
// Visibility keeps its raw meters straight through too (both layers'
// own units in layers.pde are deliberately the same GRIB2-native ones,
// not converted).
//
// The other mismatch: grib2_solarchvision's <head> declares Total Cloud
// Cover's unit as "%" (0-100, confirmed by real sample values like 67.55/
// 100.00/4.35 - see _gribParamLayer()'s own comment above), but
// LAYER_cloudcover's own declared unit is "tenth" (layers.pde) - a 0-10
// scale, matching load_NAEFS()'s own raw values (loadNAEFS.pde applies no
// conversion at all, so whatever NAEFS's own GEPS-NAEFS-RAW TCDC files
// report is taken as already being in tenths) and filter.pde's own
// scenario thresholds (3.33/6.66 - exactly 1/3 and 2/3 of 10, not of
// 100). Left unconverted, every real-world cloud-cover sample (anything
// above ~7%) would land above filter.pde's own "> 6.66" ceiling,
// permanently misclassifying every sample as the highest sky-cover
// bucket regardless of what the forecast actually says, and feeding
// postProcess_solarsUsingCloud()'s own SunPositionRadiation() a value an
// order of magnitude too large. Everything else passes through
// unconverted.
float _gribParamToLayerUnits (LAYER layer, float rawValue) {
  if (layer == LAYER_windspd) return rawValue * 3.6; // m/s -> km/h
  if (layer == LAYER_cloudcover) return rawValue / 10.0; // % -> tenths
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

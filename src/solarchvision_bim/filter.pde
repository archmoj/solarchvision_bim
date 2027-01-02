boolean filter (int dataID, int cloudCover_id, int type_of_filter, int scenario_of_sky, int now_i, int now_j, int now_k) {

  // "All scenarios" (viewport2D.pde's own skyScenarioSetting default/
  // comment: "1: all scenarios") means exactly that - don't filter by sky
  // condition at all - so it must never depend on cloud-cover data being
  // present. Checking this BEFORE num_sky is computed below (rather than
  // as one more case inside "if (num_sky != 0)", where it used to live)
  // matters specifically for a data source that has no cloud-cover layer
  // at all, e.g. ensembleForecastValues loaded via "Use Collection of
  // Forecasts" (loadGribForecast.pde's own _gribParamLayer() deliberately
  // never maps any of the ambiguous Total Cloud Cover param ids) - with
  // cloud cover undefined everywhere, num_sky was always 0, so even
  // scenario_of_sky==1 fell through to the final `return false` below,
  // silently discarding every sample (every graph - temperature, wind,
  // solar effects, all of them key every plotted point off this same
  // filter()) despite the rest of that sample's data (temperature, etc.)
  // being perfectly valid. NAEFS data never exposed this, since its own
  // per-layer file loading always includes cloud cover.
  if (scenario_of_sky == 1) return true;

  float total_sky = 0;
  int num_sky = 0;

  int start_q = now_i;
  int end_q = now_i;

  if (type_of_filter == filter_DAILY) {
    start_q = 0;
    end_q = 23;
  }

  for (int q = start_q; q <= end_q; q++) {
    float _sky = FLOAT_undefined;
    if (dataID == dataID_ensembleObservation)      _sky = ensembleObservationValues[q][now_j][cloudCover_id][now_k];
    else if (dataID == dataID_ensembleForecast) _sky = ensembleForecastValues[q][now_j][cloudCover_id][now_k];
    else if (dataID == dataID_climateEngineering)    _sky = climateEngineeringValues   [q][now_j][cloudCover_id][now_k];
    else if (dataID == dataID_climateArchive)    _sky = climateArchiveValues   [q][now_j][cloudCover_id][now_k];
    else if (dataID == dataID_climateTypicalYear)    _sky = climateTypicalYearValues   [q][now_j][cloudCover_id][now_k];
    else {
      println("ERROR: This dataID is not declared:", dataID);
    }

    if (is_undefined(_sky)) {
    } else {
      total_sky += _sky;
      num_sky += 1;
    }
  }


  if (num_sky != 0) {
    total_sky /= num_sky;

    // scenario_of_sky == 1 ("All") is handled above, before num_sky even
    // exists - it never reaches here.
    if ((scenario_of_sky == 4) && (total_sky <= 3.33)) return true;
    else if ((scenario_of_sky == 3) && (total_sky > 3.33) && (total_sky <= 6.66)) return true;
    else if ((scenario_of_sky == 2) && (total_sky > 6.66)) return true;
  }

  return false;
}

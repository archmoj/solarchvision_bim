// Loader for grib2_solarchvision's exported XML ("Collection of Forecasts"),
// called from the "Use Collection of Forecasts <filename>" console action
// (actions.pde) and from loadProject.pde's own gribForecastShouldLoad reload.
//
// Placeholder for now - fleshed out separately (see the open design notes
// in GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md): ring0 samples only, k-slots
// assigned first-come-first-served into the shared ensembleForecastValues/
// ensembleForecastFlags arrays (same arrays naefsForecast* already uses -
// currentDataSource is set to dataID_ensembleForecast, not a new id, so
// every post-processing step already written against that id keeps working
// unchanged), parameters mapped onto LAYER_ only where the id is an
// unambiguous 1:1 match.
void load_gribForecast(String filename) {
  println("load_gribForecast: not yet implemented (filename=" + filename + ")");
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

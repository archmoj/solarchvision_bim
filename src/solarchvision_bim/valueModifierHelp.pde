// One-line "what is this for" help text for a subset of
// valueModifier.pde's own commands, keyed by the exact `command` string
// each ValueModifier method passes to UI_rollout.Spinner(...)/
// SpinnerDouble(...) - shown as a hover tooltip by uiRollout.pde's
// _Spinner() (see its own "Help tooltip on hover" comment) when the
// mouse rests on a spinner whose command has an entry here.
//
// Not every one of valueModifier.pde's ~310 commands has an entry yet -
// a command missing from this map simply shows no tooltip (_Spinner()
// checks containsKey() first), so this can be filled in incrementally
// rather than needing all of them at once. Built once, from
// drawInitialFrames.pde, the same way actions.pde's own
// build_allActions() is - see that file's own call site.
HashMap<String, String> valueModifierHelp;

void build_valueModifierHelp () {
  valueModifierHelp = new HashMap<String, String>();

  // --- Date/time range a study samples (valueModifier.pde's Time/Date group) ---
  valueModifierHelp.put("End Day", "The last day of the year (1-366) in a study's active date range.");
  valueModifierHelp.put("Day Increment", "How many days apart each sampled day is, when a study scans across its date range.");
  valueModifierHelp.put("Days Merged Count", "How many consecutive days are merged/averaged together into one sampled day.");
  valueModifierHelp.put("Date", "The day of year (0-364) currently shown in the viewport.");
  valueModifierHelp.put("Begin Day", "The first day of the year (0-364) in the sun-angle/shading date range. Command-line/script only - no UI spinner is wired up for this one yet.");
  valueModifierHelp.put("Day", "The calendar day of month currently shown in the viewport.");
  valueModifierHelp.put("Month", "The calendar month currently shown in the viewport.");
  valueModifierHelp.put("Year", "The calendar year currently shown in the viewport.");
  valueModifierHelp.put("Hour", "The hour of day used for shading/sun-angle calculations. Command-line/script only - no UI spinner is wired up for this one yet.");
  valueModifierHelp.put("Start Hour", "The first hour of day (0-23) included in a study's simulation run.");
  valueModifierHelp.put("End Hour", "The last hour of day (0-23) included in a study's simulation run.");

  // --- Which climate-archive/ensemble records a study samples from ---
  valueModifierHelp.put("Sample Year Start", "The first calendar year sampled from the climate archive for a study.");
  valueModifierHelp.put("Sample Year End", "The last calendar year sampled from the climate archive for a study.");
  valueModifierHelp.put("Sample Member Start", "The first ensemble-forecast member included when sampling.");
  valueModifierHelp.put("Sample Member End", "The last ensemble-forecast member included when sampling.");
  valueModifierHelp.put("Sample Station Start", "The first observation station included when sampling.");
  valueModifierHelp.put("Sample Station End", "The last observation station included when sampling.");
  valueModifierHelp.put("Ensemble Observation Max Days", "The maximum number of most-recent observation days considered for the ensemble-observation sample.");

  valueModifierHelp.put("Sky Scenario Setting", "Which of the 4 built-in sky-condition scenarios a study's solar calculations use.");
  valueModifierHelp.put("Temporal Filter Setting", "Toggles whether a temporal filter is applied when combining sampled days.");

  valueModifierHelp.put("Location Latitude", "The site's geographic latitude, in decimal degrees - used for every solar-position and climate-data lookup.");
  valueModifierHelp.put("Location Longitude", "The site's geographic longitude, in decimal degrees - used for every solar-position and climate-data lookup.");

  // --- Climate/ensemble station-map display toggles (viewportMap.pde's
  // own drawStationDataset() implements this exact All/Near pattern for
  // all 5 datasets below: "All" is 0=off, 1=station markers only,
  // 2=markers+labels; "Near" separately highlights and labels whichever
  // one station is nearest the current site) ---
  valueModifierHelp.put("Climate Typical Year Display All", "Shows the Typical Year dataset's stations on the map (0 = off, 1 = markers, 2 = markers + labels).");
  valueModifierHelp.put("Climate Typical Year Display Near", "Highlights and labels whichever Typical Year station is nearest the current site.");
  valueModifierHelp.put("Climate Engineering Display All", "Shows the Engineering climate dataset's stations on the map (0 = off, 1 = markers, 2 = markers + labels).");
  valueModifierHelp.put("Climate Engineering Display Near", "Highlights and labels whichever Engineering climate station is nearest the current site.");
  valueModifierHelp.put("Climate Archive Display All", "Shows the Climate Archive dataset's stations on the map (0 = off, 1 = markers, 2 = markers + labels).");
  valueModifierHelp.put("Climate Archive Display Near", "Highlights and labels whichever Climate Archive station is nearest the current site.");
  valueModifierHelp.put("Ensemble Observation Display All", "Shows the Ensemble Observation dataset's stations on the map (0 = off, 1 = markers, 2 = markers + labels).");
  valueModifierHelp.put("Ensemble Observation Display Near", "Highlights and labels whichever Ensemble Observation station is nearest the current site.");
  valueModifierHelp.put("NAEFS Forecast Display All", "Shows the NAEFS ensemble-forecast dataset's stations on the map (0 = off, 1 = markers, 2 = markers + labels).");
  valueModifierHelp.put("NAEFS Forecast Display Near", "Highlights and labels whichever NAEFS forecast station is nearest the current site.");
}

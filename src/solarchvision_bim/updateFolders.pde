// Resets Folder_Project to the default project - startup's own first
// project, before anything has been opened or newly created. Kept
// separate from update_project_folders() below (which this is always
// followed by - see drawInitialFrames.pde) specifically so that
// update_project_info() (fileSelected.pde, called from both
// _fileSelected_Open() and _fileSelected_New()) can call
// update_project_folders() on its own, AFTER it has already set
// Folder_Project to the just-opened/just-created project's own real
// folder - update_project_folders() previously hardcoded this same
// default assignment itself, silently overwriting whatever
// update_project_info() had just set and making OPEN/NEW unable to
// actually switch projects via this path at all.
void reset_project_folder_to_default () {
  Folder_Project = BaseFolder + "/projects/model-01";
}

// Derives every other project-scoped folder from Folder_Project as it
// currently stands - does NOT itself decide what Folder_Project is.
// Callers that want the startup default call reset_project_folder_to_default()
// immediately before this; callers switching to a different project
// (update_project_info()) set Folder_Project themselves first instead.
void update_project_folders () {

  Folder_GEOMET = Folder_Project + "/data/GEOMET" + "/" + RunStamp;

  Folder_naefsForecast = Folder_Project + "/data/NAEFS";
  Folder_ensembleObservation = Folder_Project + "/data/SWOB";
  // Default starting folder for the "Use Collection of Forecasts" file
  // dialog (fileSelected.pde) - there's no fixed per-station layout here
  // the way Folder_naefsForecast's own "/data/NAEFS" has, since
  // grib2_solarchvision's own output is one file per station rather than
  // per-domain-per-station; this just gives the dialog a sensible place
  // to open to.
  Folder_gribForecast = Folder_Project + "/data/GRIB2";

  Folder_Shadings = Folder_Project + "/shadings";

  Folder_Terrain = Folder_Project + "/terrain";

  Folder_Export      = Folder_Project + "/export";
  Folder_Export3D    = Folder_Export + "/3D" + "/" + RunStamp;
  Folder_Graphics    = Folder_Export + "/graphics" + "/" + RunStamp;
  Folder_ScreenShots = Folder_Export + "/screenshots" + "/" + RunStamp;

  String[] filenames = OPESYS.getFiles(Folder_ScreenShots);
  if (filenames != null) SavedScreenShots = filenames.length;
}

String Folder_Export;
String Folder_Project;
String Folder_Graphics;
String Folder_Export3D;
String Folder_ScreenShots;
String Folder_Shadings;

String Folder_Input;

String Folder_climateTypicalYear;
String Folder_climateEngineering;
String Folder_climateArchive;
String Folder_ensembleObservation;
String Folder_naefsForecast;
String Folder_gribForecast;
String Folder_GEOMET;

String Folder_Coordinates;

String Folder_Terrain;
String Folder_People;
String Folder_Trees;

String Folder_Import;

String Folder_Command;
// Parsed "commands" object of command/commands.json, keyed by each
// command's exact registered name (see that file's own "$comment").
// Null whenever the file is missing, unreadable, or malformed - every
// caller (today, just uiMenuBar.pde's drawChildRow()/showMenuItemHint(),
// for its optional hover hint) must tolerate that and show nothing, the
// same as a command that was never seeded with a "summary" to begin
// with. Loaded once at startup; this is read-only reference data, never
// written back, so there's nothing to reload later the way a project's
// own folders are.
JSONObject commandDescriptions;

// Same BaseFolder-relative lookup update_input_folders() uses for
// Folder_Input just below - command/ sits at the same level as input/
// (both siblings of src/), so the already-resolved BaseFolder already
// gets both right, in a source checkout and in a packaged dist/ build
// alike (locateBaseFolder()'s own walk-up just finds "input" higher up
// in a packaged build, carrying command/ along with it since they're
// siblings).
void loadCommandDescriptions () {
  Folder_Command = BaseFolder + "/command";

  // Same try/catch as importGeojson.pde's own loadJSONObject() call -
  // loadJSONObject() returns null for a missing/unreadable file, but
  // throws straight out of its own parser for a syntax error instead,
  // so only the try/catch covers every bad-input case consistently.
  JSONObject root = null;
  try {
    root = loadJSONObject(Folder_Command + "/commands.json");
  }
  catch (Exception e) {
    root = null;
  }

  commandDescriptions = null;
  if (root != null) {
    try {
      commandDescriptions = root.getJSONObject("commands");
    }
    catch (Exception e) {
      commandDescriptions = null;
    }
  }
}

// Returns the one-line "summary" for a registered command name, or null
// if commandDescriptions didn't load, no form of the name is in it, or
// that entry has no "summary". Never throws - callers (the menu hover
// hint, the toolbar's resolveToolbarCommandName()) are already expected
// to show nothing for the many names that were never meant to resolve
// here (a composite label built from fragments such as ___divider___,
// or resolveToolbarCommandName() returning null outright - the old
// dynamically-numbered "3D-model N"/"Layout N" buttons used to be in
// this category too, before both were converted to individual literal
// putAction(...) calls with their own commands.json entries).
//
// Tries the name exactly as given first - commands.json's keys are
// normally case-sensitive, matching scripts/extract_command_names.py's
// own output, and every menu-item label matches this way (uiMenuBar.pde's
// own label IS its registered name, confirmed directly against
// runSelectedItem()'s own lookup). Only falls back to an uppercase
// match when that fails - needed for a handful of toolbar-resolved
// names (runScriptLine()'s own argument, e.g. "Tree1"/"Mesh"/
// "PolygonMesh") that runScriptLine() itself resolves case-insensitively
// at runtime (parts[0].toUpperCase() in ___executeScriptLine___,
// runScript.pde) but which extract_command_names.py only ever recorded
// in their ALL-CAPS case="..." form ("TREE1"/"MESH"/"POLYGONMESH").
String lookupCommandSummary (String registeredName) {
  if (commandDescriptions == null || registeredName == null) return null;
  try {
    if (commandDescriptions.hasKey(registeredName)) {
      JSONObject entry = commandDescriptions.getJSONObject(registeredName);
      return entry.hasKey("summary") ? entry.getString("summary") : null;
    }
    String upper = registeredName.toUpperCase();
    if (!upper.equals(registeredName) && commandDescriptions.hasKey(upper)) {
      JSONObject entry = commandDescriptions.getJSONObject(upper);
      return entry.hasKey("summary") ? entry.getString("summary") : null;
    }
    return null;
  }
  catch (Exception e) {
    return null;
  }
}

// Finds the closest registered command name to `typed` (case-insensitive
// Levenshtein edit distance over commandDescriptions.keys() - the same
// nearly-complete 1352/1355 pool every other commandDescriptions lookup
// here already uses) for a "Did you mean...?" suggestion when a typed
// command didn't match anything at all - runScript.pde's own
// UnrecognizedCommand path. A deliberately different trigger and
// matching strategy from the console bar's ghost-text completion
// (uiConsoleBar.pde's computeGhostSuggestion()): that one only ever
// fires on a clean PREFIX while still actively typing; this one fires
// once a full line was submitted and rejected outright, where the
// mismatch is just as often a transposition or substitution in the
// middle of the word (e.g. "SRCALE" for "SCALE") that a prefix match
// would never catch. Returns null if commandDescriptions never loaded,
// `typed` is empty, or the closest candidate is still too far off to be
// a plausible typo rather than just an unrelated, genuinely wrong name.
String suggestClosestCommandName (String typed) {
  if (commandDescriptions == null || typed == null || typed.equals("")) return null;

  String typedLower = typed.toLowerCase();
  String best = null;
  int bestDistance = Integer.MAX_VALUE;

  for (Object keyObj : commandDescriptions.keys()) {
    String candidate = keyObj.toString();
    int distance = levenshteinDistance(typedLower, candidate.toLowerCase());
    // Same tie-break as the console bar's own ghost-text completion
    // (uiConsoleBar.pde's computeGhostSuggestion()) - prefer the
    // shorter name. Ties are common here (e.g. "ROTATX" is exactly one
    // edit away from both "ROTATE" and "ROTATEX"), and without this,
    // which one wins would otherwise just depend on
    // commandDescriptions.keys()'s own, unspecified iteration order.
    if (
      (distance < bestDistance) ||
      ((distance == bestDistance) && (best != null) && (candidate.length() < best.length()))
    ) {
      bestDistance = distance;
      best = candidate;
    }
  }

  if (best == null) return null;

  // A real typo is usually just one or two characters off - reject a
  // "closest" match that's still far enough away that suggesting it
  // would more likely confuse than help (e.g. a single stray character
  // typed alone shouldn't suggest some unrelated, much longer command
  // name just because it happened to be the least-wrong candidate).
  int threshold = max(2, typed.length() / 3);
  return (bestDistance <= threshold) ? best : null;
}

// Standard dynamic-programming Levenshtein (edit) distance between two
// strings: the minimum number of single-character insertions,
// deletions, or substitutions needed to turn one into the other. Pure
// utility, no dependency on commandDescriptions or anything else here -
// kept alongside suggestClosestCommandName() (above), its only caller.
int levenshteinDistance (String a, String b) {
  int[][] dp = new int[a.length() + 1][b.length() + 1];
  for (int i = 0; i <= a.length(); i++) dp[i][0] = i;
  for (int j = 0; j <= b.length(); j++) dp[0][j] = j;

  for (int i = 1; i <= a.length(); i++) {
    for (int j = 1; j <= b.length(); j++) {
      int substitutionCost = (a.charAt(i - 1) == b.charAt(j - 1)) ? 0 : 1;
      int deletion = dp[i - 1][j] + 1;
      int insertion = dp[i][j - 1] + 1;
      int substitution = dp[i - 1][j - 1] + substitutionCost;
      dp[i][j] = min(deletion, min(insertion, substitution));
    }
  }

  return dp[a.length()][b.length()];
}

void update_input_folders () {
  Folder_Input = BaseFolder + "/input";

  Folder_climateTypicalYear = Folder_Input + "/climate/TMYEPW";
  Folder_climateEngineering = Folder_Input + "/climate/CWEEDS";
  Folder_climateArchive = Folder_Input + "/climate/CLMREC";

  Folder_Coordinates = Folder_Input + "/coordinates";

  Folder_People = Folder_Input + "/images/people";
  Folder_Trees = Folder_Input + "/images/trees";

  Folder_Import = BaseFolder + "/import";

  Moon3D.Filename = Folder_Input + "/images/moon/Moon.jpg";
  Sun3D.Filename = Folder_Input + "/images/sun/Sun.jpg";
  Sky3D.Filename = Folder_Input + "/images/universe/8k_stars_milky_way.jpg";

  // Venus uses its own atmosphere texture, not its surface one - the
  // surface map is a radar composite (its real cloud deck is opaque at
  // visible wavelengths), so the atmosphere texture is the one that
  // actually matches what a sphere lit by the Sun and viewed at
  // visible wavelengths should show.
  Mercury3D.Filename = Folder_Input + "/images/planets/2k_mercury.jpg";
  Venus3D.Filename   = Folder_Input + "/images/planets/2k_venus_atmosphere.jpg";
  Mars3D.Filename     = Folder_Input + "/images/planets/2k_mars.jpg";
  Jupiter3D.Filename = Folder_Input + "/images/planets/2k_jupiter.jpg";
  Saturn3D.Filename   = Folder_Input + "/images/planets/2k_saturn.jpg";

  // A radial strip (2048x125) rather than a map of the ring's own
  // surface - the horizontal axis alone runs from the ring system's
  // inner edge (U=0) to its outer edge (U=1), carrying each band's own
  // color AND alpha (the gaps between bands, like the Cassini
  // Division, are genuinely transparent here, not just dark); the
  // vertical axis barely varies, so Planet3D's own ring geometry reads
  // one fixed row throughout (see that file's own comment on
  // build_win3DCache_ring()).
  Saturn3D.RingFilename = Folder_Input + "/images/planets/2k_saturn_ring_alpha.png";

  WORLD.ViewFolder = Folder_Input + "/images/worldmap";
  Earth3D.Path = Folder_Input +
      "/images/earth";
  //  "/images/earth_high_res";
}

void locateBaseFolder () {
  BaseFolder = sketchPath();
  boolean foundInputFolder = false;
  File inputDir;
  // walk up the folders to find the input directory
  for (int i = 0; i < 3; i++) {
    inputDir = new File(BaseFolder, "input");
    if (inputDir.exists() && inputDir.isDirectory()) {
      foundInputFolder = true;
      break;
    }
    BaseFolder += "/..";
  }
  if (!foundInputFolder) {
    println("Error: Unable to locate input directory.");
    System.exit(1);
  }
}

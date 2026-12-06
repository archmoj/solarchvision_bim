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

// One-line "what is this for" help text for every one of valueModifier.pde's
// commands (and the two script-only ones in actions.pde's own
// selectActivityIndex()/selectWbsNodeIndex() that use a literal string
// instead of valueModifier.pde's usual `String command = "...";`), keyed
// by the exact command string each passes to UI_rollout.Spinner(...)/
// SpinnerDouble(...) - shown as a hover tooltip by uiRollout.pde's
// _Spinner() (see its own "Help tooltip on hover" comment) when the
// mouse rests on a spinner whose command has an entry here.
//
// A command missing from this map simply shows no tooltip (_Spinner()
// checks containsKey() first), so new commands can be added here without
// needing every one at once. Built once, from drawInitialFrames.pde, the
// same way actions.pde's own build_allActions() is - see that file's own
// call site.
//
// Most of these are written from the field's own name, range and
// (where one exists) the comment already sitting next to it in
// valueModifier.pde itself - not independently verified against every
// subsystem's actual runtime behavior, so treat a specific numeric claim
// here (what a particular index value selects, say) as a best-effort
// reading of the code, not a guarantee.
HashMap<String, String> valueModifierHelp;

void build_valueModifierHelp () {
  valueModifierHelp = new HashMap<String, String>();

  // --- Date/time range a study samples ---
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

  // --- Creator tool: general-purpose settings applied to the next shape it creates ---
  valueModifierHelp.put("Add To Last Group", "Toggles whether the next shape the Creator tool makes joins the most recently created group instead of starting a new one.");
  valueModifierHelp.put("Creator Material", "Which material slot a newly created shape is assigned.");
  valueModifierHelp.put("Creator Tessellation", "The tessellation (subdivision) level used when meshing a newly created shape.");
  valueModifierHelp.put("Creator Layer", "Which layer a newly created shape is placed on.");
  valueModifierHelp.put("Creator Visibility", "A newly created shape's visibility state (-1/0/1).");
  valueModifierHelp.put("Creator Weight", "A newly created point/vertex's own weight value.");
  valueModifierHelp.put("Creator Closed", "Whether a newly created curve/profile is closed into a loop (1) or left open (0).");
  valueModifierHelp.put("Creator Orientation", "A newly created shape's rotation angle, in degrees (0-360).");
  valueModifierHelp.put("Creator Length", "A newly created shape's own length.");
  valueModifierHelp.put("Creator Width", "A newly created shape's own width.");
  valueModifierHelp.put("Creator Height", "A newly created shape's own height.");
  valueModifierHelp.put("Creator Volume", "A newly created shape's own target volume.");
  valueModifierHelp.put("Creator Snap Mode Index", "Which snap mode is used when positioning a newly created shape.");
  valueModifierHelp.put("Creator Sphere Degree", "How many sides/facets a newly created sphere preset uses.");
  valueModifierHelp.put("Creator Cylinder Degree", "How many sides/facets a newly created cylinder preset uses.");
  valueModifierHelp.put("Creator Cone Degree", "How many sides/facets a newly created cone preset uses.");
  valueModifierHelp.put("Creator Polygon Degree", "How many sides a newly created polygon preset uses.");
  valueModifierHelp.put("Creator Person Type Index", "Which built-in person/figure model a newly created person entity uses.");
  valueModifierHelp.put("Creator Plant Type Index", "Which built-in tree/plant model a newly created plant entity uses.");

  // --- Creator tool: the 21-preset parametric-surface generator (add_ParametricSurface) ---
  valueModifierHelp.put("Creator Parametric Type Index", "Which of the built-in parametric-surface presets (Torus, Hyperboloid, Helicoid, Catenoid, Conoid, Tractricoid, Monkey Saddle, Scherk's Surface, Dini's Surface, Seashell, Torus Knot, Supertoroid, Enneper Surface, and others) a newly created parametric surface uses.");
  valueModifierHelp.put("Creator Torus Outer Radius", "Only used by the Torus preset - the ring's own farthest reach from its center.");
  valueModifierHelp.put("Creator Torus Inner Radius", "Only used by the Torus preset - the ring's own hole edge, the closest the tube comes to center (0 = the hole has shrunk to a point).");
  valueModifierHelp.put("Creator Paraboloid Dome Depth Scale", "Only used by the Paraboloid Dome preset - widens or narrows the apex-to-rim spread.");
  valueModifierHelp.put("Creator Hyperboloid Height Scale", "Only used by the Hyperboloid of Revolution preset - stretches the height domain, shrinking the waist's proportion of the open ends.");
  valueModifierHelp.put("Creator Helicoid Turns", "Only used by the Helicoid preset - how many full turns the ramp winds through.");
  valueModifierHelp.put("Creator Catenoid Height Scale", "Only used by the Catenoid preset - how much the shape is stretched in height.");
  valueModifierHelp.put("Creator Tractricoid T Max", "Only used by the Tractricoid preset - how far the tractrix parameter runs; larger values pinch the narrow end in further.");
  valueModifierHelp.put("Creator Scherk Half Width", "Only used by the Scherk's Surface preset - how far the shape's domain is remapped before its cosine formula is applied.");
  valueModifierHelp.put("Creator Dini T Max", "Only used by the Dini's Surface preset - same role as Creator Tractricoid T Max, kept as its own independent field.");
  valueModifierHelp.put("Creator Dini Twist Pitch", "Only used by the Dini's Surface preset - how much the shape rises per radian of twist on top of its base profile (0 = a plain Tractricoid).");
  valueModifierHelp.put("Creator Seashell Turns", "Only used by the Seashell preset - how many full turns the spiral winds through.");
  valueModifierHelp.put("Creator Seashell Growth", "Only used by the Seashell preset - the log-spiral's own curvature, how convex the ramp from the pointed apex to the full-size opening is.");
  valueModifierHelp.put("Creator Seashell Height Scale", "Only used by the Seashell preset - how much the spiral climbs in height (0 flattens it to a flat spiral disk).");
  valueModifierHelp.put("Creator Seashell Outer Radius", "Only used by the Seashell preset - the ring's own farthest reach from center at the shell's outermost coil (the opening).");
  valueModifierHelp.put("Creator Seashell Inner Radius", "Only used by the Seashell preset - the ring's own hole edge at the outermost coil (0 = the opening closes to a point).");
  valueModifierHelp.put("Creator Dome Frequency", "Only used by the Dome Surface preset - how many ripples/bulges appear across the surface.");
  valueModifierHelp.put("Creator Egg Crate Amplitude", "Only used by the Egg-Crate Surface preset - the bump/dip height scale (0 = a flat grid).");
  valueModifierHelp.put("Creator Monkey Saddle Coefficient", "Only used by the Monkey Saddle preset - the strength of its saddle valleys/ridges (0 = a plain ripple, no saddle).");
  valueModifierHelp.put("Creator Conoid Line Y", "Only used by the Conoid preset - the straight rail's own y position (south side), independent of Creator Conoid Arch Y.");
  valueModifierHelp.put("Creator Conoid Arch Y", "Only used by the Conoid preset - the vertical arch's own y position (north side), independent of Creator Conoid Line Y.");
  valueModifierHelp.put("Creator Torus Knot P", "Only used by the Torus Knot preset - how many times the knot winds around the main (toroidal) axis.");
  valueModifierHelp.put("Creator Torus Knot Q", "Only used by the Torus Knot preset - how many times the knot winds through the hole (poloidal); (P,Q) = (2,3) is the classic trefoil knot.");
  valueModifierHelp.put("Creator Torus Knot Outer Radius", "Only used by the Torus Knot preset - the knot's own centerline path's farthest reach from the main axis.");
  valueModifierHelp.put("Creator Torus Knot Inner Radius", "Only used by the Torus Knot preset - the knot's own centerline path's closest approach to the main axis.");
  valueModifierHelp.put("Creator Torus Knot Tube Radius", "Only used by the Torus Knot preset - the actual thickness of the knotted strand itself, independent of its path radii.");
  valueModifierHelp.put("Creator Supertoroid Outer Radius", "Only used by the Supertoroid preset - same role as Creator Torus Outer Radius.");
  valueModifierHelp.put("Creator Supertoroid Inner Radius", "Only used by the Supertoroid preset - same role as Creator Torus Inner Radius (0 = a horn-shaped supertoroid).");
  valueModifierHelp.put("Creator Supertoroid Tube Roundness", "Only used by the Supertoroid preset - the tube cross-section's own superellipse exponent (1 = a plain circle, below pinches it square, above pinches it star-shaped).");
  valueModifierHelp.put("Creator Supertoroid Ring Roundness", "Only used by the Supertoroid preset - same roundness role as Creator Supertoroid Tube Roundness, applied to the ring's own footprint instead.");
  valueModifierHelp.put("Creator Enneper Extent", "Only used by the Enneper Surface preset - how far its parameters run before folding into the surface's signature self-intersecting ruffles; small values stay a gentle saddle.");
  valueModifierHelp.put("Creator Parametric Steps U", "The grid resolution (number of steps) in the u direction, shared across every parametric-surface preset.");
  valueModifierHelp.put("Creator Parametric Steps V", "The grid resolution (number of steps) in the v direction, shared across every parametric-surface preset.");

  // --- Creator tool: superellipsoid-family roundness exponents ---
  valueModifierHelp.put("Creator Uniform Superellipsoid Power", "The roundness exponent applied equally to all three axes of a newly created superellipsoid-based shape.");
  valueModifierHelp.put("Creator Superellipsoid Power X", "The roundness exponent for a newly created superellipsoid shape's own X axis (1 = ellipsoid, lower = boxier, higher = more pinched/star-like).");
  valueModifierHelp.put("Creator Superellipsoid Power Y", "The roundness exponent for a newly created superellipsoid shape's own Y axis.");
  valueModifierHelp.put("Creator Superellipsoid Power Z", "The roundness exponent for a newly created superellipsoid shape's own Z axis.");
  valueModifierHelp.put("Creator Box Power X", "The Box preset's own roundness exponent on its X axis - kept independent of the other superellipsoid-based shapes' own settings.");
  valueModifierHelp.put("Creator Box Power Y", "The Box preset's own roundness exponent on its Y axis.");
  valueModifierHelp.put("Creator Box Power Z", "The Box preset's own roundness exponent on its Z axis.");
  valueModifierHelp.put("Creator Octahedron Power X", "The Octahedron preset's own roundness exponent on its X axis.");
  valueModifierHelp.put("Creator Octahedron Power Y", "The Octahedron preset's own roundness exponent on its Y axis.");
  valueModifierHelp.put("Creator Octahedron Power Z", "The Octahedron preset's own roundness exponent on its Z axis.");
  valueModifierHelp.put("Creator Sphere Power X", "The Sphere preset's own roundness exponent on its X axis.");
  valueModifierHelp.put("Creator Sphere Power Y", "The Sphere preset's own roundness exponent on its Y axis.");
  valueModifierHelp.put("Creator Sphere Power Z", "The Sphere preset's own roundness exponent on its Z axis.");
  valueModifierHelp.put("Creator Cylinder Power X", "The Cylinder preset's own roundness exponent on its X axis.");
  valueModifierHelp.put("Creator Cylinder Power Y", "The Cylinder preset's own roundness exponent on its Y axis.");
  valueModifierHelp.put("Creator Cylinder Power Z", "The Cylinder preset's own roundness exponent on its Z axis.");
  valueModifierHelp.put("Creator Cushion Power X", "The Cushion preset's own roundness exponent on its X axis.");
  valueModifierHelp.put("Creator Cushion Power Y", "The Cushion preset's own roundness exponent on its Y axis.");
  valueModifierHelp.put("Creator Cushion Power Z", "The Cushion preset's own roundness exponent on its Z axis.");

  // --- Creator tool: procedural tree generator (Model1D) ---
  valueModifierHelp.put("Creator Model1D Type Index", "Which built-in branching/growth pattern a newly created procedural tree (Model1D) uses.");
  valueModifierHelp.put("Creator Model1D Degree Max", "The maximum branching recursion depth (how many branch generations) for a newly created tree.");
  valueModifierHelp.put("Creator Model1D Seed", "The random seed used to generate a newly created tree's shape.");
  valueModifierHelp.put("Creator Model1D Trunk Size", "The trunk's own size for a newly created tree.");
  valueModifierHelp.put("Creator Model1D Leaf Size", "The leaf size for a newly created tree.");
  valueModifierHelp.put("Creator Model1D Branch Tilt", "The angle each branch tilts away from its parent branch.");
  valueModifierHelp.put("Creator Model1D Branch Twist", "The angle each branch is twisted around its own axis relative to its parent.");
  valueModifierHelp.put("Creator Model1D Branch Ratio", "How much smaller each successive branch generation is relative to its parent.");
  valueModifierHelp.put("Creator Model1D Tree Base", "The base/root size of a newly created tree.");

  // --- Modifier tool: applied to the current selection ---
  valueModifierHelp.put("Modifier Opening Depth", "How deep an opening (e.g. a window/door reveal) is cut into the selected face(s) - can be negative to push the other way.");
  valueModifierHelp.put("Modifier Opening Area", "The fraction (0-1) of the selected face's own area left open.");
  valueModifierHelp.put("Modifier Opening Deviation", "How much random variation (0-1) is applied to each opening's own size or placement.");
  valueModifierHelp.put("Modifier Tessellate Rows", "How many rows the selected face is subdivided into when tessellated.");
  valueModifierHelp.put("Modifier Tessellate Columns", "How many columns the selected face is subdivided into when tessellated.");
  valueModifierHelp.put("Tile Edge Size", "The edge length of each tile in a tiling pattern applied to the selection.");
  valueModifierHelp.put("Tile Rotation", "The rotation angle applied to each tile in a tiling pattern.");
  valueModifierHelp.put("Tile Star Spike Angle", "Turns each tile into a star shape; 0 disables it, positive puts spikes at the tile's own corners, negative puts them at the middle of each edge.");
  valueModifierHelp.put("Modifier Offset Amount", "How far the selected face/edge is offset (pushed outward or inward) along its own normal.");
  valueModifierHelp.put("Modifier Inset Depth", "How deep the selected face is inset (pushed inward) before leaving a border ring.");
  valueModifierHelp.put("Modifier Relax Amount", "How much the selected vertices are smoothed toward their neighbors' average position.");
  valueModifierHelp.put("Modifier Skew XY", "How much the selected geometry is sheared in the XY plane.");
  valueModifierHelp.put("Modifier Skew XZ", "How much the selected geometry is sheared in the XZ plane.");
  valueModifierHelp.put("Modifier Skew YZ", "How much the selected geometry is sheared in the YZ plane.");
  valueModifierHelp.put("Modifier Twist X", "How many degrees the selected geometry is twisted around the X axis.");
  valueModifierHelp.put("Modifier Twist Y", "How many degrees the selected geometry is twisted around the Y axis.");
  valueModifierHelp.put("Modifier Twist Z", "How many degrees the selected geometry is twisted around the Z axis.");
  valueModifierHelp.put("Modifier Bend XY", "How many degrees the selected geometry is bent in the XY plane.");
  valueModifierHelp.put("Modifier Bend XZ", "How many degrees the selected geometry is bent in the XZ plane.");
  valueModifierHelp.put("Modifier Bend YZ", "How many degrees the selected geometry is bent in the YZ plane.");
  valueModifierHelp.put("Modifier Passive Solar Touch Step", "The step size used when nudging a passive-solar shading element until it just touches its target.");
  valueModifierHelp.put("Modifier Passive Solar Touch Angle", "The angle (0-90 deg) a passive-solar shading element is tilted to when sized by its own touch step.");
  valueModifierHelp.put("Modifier Passive Solar Inset Depth", "How deep a passive-solar shading element is inset from the face it shades.");
  valueModifierHelp.put("Modifier Passive Solar Inset Step", "The step size used when nudging a passive-solar shading element's own inset depth.");
  valueModifierHelp.put("Modifier Weld Threshold", "The maximum distance between two vertices for them to be merged (welded) together.");
  valueModifierHelp.put("Modifier Corrugate Bump Amount", "How far each vertex is bumped, as a fraction of its own local quad size, when corrugating the selected faces.");

  // --- Selection tools ---
  valueModifierHelp.put("Soft Selection Falloff Power", "How sharply a soft selection's influence falls off with distance from the selected vertex - higher is a tighter, more localized falloff.");
  valueModifierHelp.put("Soft Selection Falloff Radius", "How far a soft selection's influence reaches out from the selected vertex.");
  valueModifierHelp.put("Position Vector Index", "Which position component (axis) of the current selection is being edited.");
  valueModifierHelp.put("Rotation Vector Index", "Which rotation component (axis) of the current selection is being edited.");
  valueModifierHelp.put("Scale Vector Index", "Which scale component (axis) of the current selection is being edited.");
  valueModifierHelp.put("Position Selection", "Moves the current selection by this amount, along whichever axis Position Vector Index has chosen.");
  valueModifierHelp.put("Rotation Selection", "Rotates the current selection by this many degrees, around whichever axis Rotation Vector Index has chosen.");
  valueModifierHelp.put("Scale Selection", "Scales the current selection by this factor, along whichever axis Scale Vector Index has chosen.");
  valueModifierHelp.put("Pivot Alignment X", "Where the selection's pivot point sits along its own bounding box's X axis (e.g. min/center/max).");
  valueModifierHelp.put("Pivot Alignment Y", "Where the selection's pivot point sits along its own bounding box's Y axis.");
  valueModifierHelp.put("Pivot Alignment Z", "Where the selection's pivot point sits along its own bounding box's Z axis.");

  // --- Terrain ---
  valueModifierHelp.put("Terrain Load Textures", "Triggers loading the terrain's texture/imagery files from disk.");
  valueModifierHelp.put("Terrain Load Mesh", "Triggers loading the terrain's mesh/elevation data from disk.");
  valueModifierHelp.put("Terrain Skip Start", "How many terrain data points are skipped from the start when loading (to crop or downsample a large dataset).");
  valueModifierHelp.put("Terrain Skip End", "How many terrain data points are skipped from the end when loading.");
  valueModifierHelp.put("Terrain Display Surface", "Toggles showing the terrain's solid surface in the viewport.");
  valueModifierHelp.put("Terrain Display Texture", "Toggles showing the terrain's texture/imagery in the viewport.");
  valueModifierHelp.put("Terrain Display Points", "Toggles showing the terrain's raw data points in the viewport.");
  valueModifierHelp.put("Terrain Display Depth", "Toggles showing the terrain with depth/elevation shading.");
  valueModifierHelp.put("Terrain displayTessellation", "How finely the terrain's own mesh is subdivided for display.");

  // --- Whole-collection display toggles (every entity of that type, regardless of selection) ---
  valueModifierHelp.put("Model2Ds Display All", "Toggles whether every Model2D (2D model) entity is shown in the viewport.");
  valueModifierHelp.put("Model1Ds Display All", "Toggles whether every Model1D (procedural tree) entity is shown in the viewport.");
  valueModifierHelp.put("Model1Ds Display Leaves", "Toggles whether Model1D trees show their leaves.");
  valueModifierHelp.put("Polylines Display All", "Toggles whether every polyline entity is shown in the viewport.");
  valueModifierHelp.put("Faces Display All", "Toggles whether every face entity is shown in the viewport.");
  valueModifierHelp.put("Solids Display All", "Toggles whether every solid entity is shown in the viewport.");
  valueModifierHelp.put("Sections Display All", "Toggles whether every section entity is shown in the viewport.");
  valueModifierHelp.put("Cameras Display All", "Toggles whether every camera is shown in the viewport.");
  valueModifierHelp.put("WindFlows Display All", "Toggles whether every wind-flow result is shown in the viewport.");

  // --- Wind roses ---
  valueModifierHelp.put("WindRoses displayImage", "Toggles showing a wind rose's own background image.");
  valueModifierHelp.put("Wind Roses Plane Size", "The size of the plane a wind rose diagram is drawn on.");
  valueModifierHelp.put("Wind Roses Image Resolution", "The pixel resolution used when rendering a wind rose diagram to an image.");

  // --- Sky dome: sky, stars, sun, moon, earth, troposphere, planets ---
  valueModifierHelp.put("Sky3D Display Surface", "Toggles showing the sky dome's own solid surface.");
  valueModifierHelp.put("Sky3D Display Stars Texture", "Toggles showing the sky dome's starfield texture.");
  valueModifierHelp.put("Sky3D displayTessellation", "How finely the sky dome's own mesh is subdivided for display.");
  valueModifierHelp.put("Sky3D Radius", "The sky dome's own radius.");
  valueModifierHelp.put("Tropo3D Display Surface", "Toggles showing the troposphere layer's own solid surface.");
  valueModifierHelp.put("Tropo3D Display Texture", "Toggles showing the troposphere layer's own texture.");
  valueModifierHelp.put("Earth3D Display Surface", "Toggles showing the Earth model's own solid surface.");
  valueModifierHelp.put("Earth3D Display Texture", "Toggles showing the Earth model's own texture.");
  valueModifierHelp.put("Earth3D Level Of Detail", "The mesh detail (subdivision) scale used for the Earth model.");
  valueModifierHelp.put("Moon3D Display Surface", "Toggles showing the Moon model's own solid surface.");
  valueModifierHelp.put("Moon3D Display Texture", "Toggles showing the Moon model's own texture.");
  valueModifierHelp.put("Moon3D Fit In Sky Dome", "Toggles scaling the Moon model to realistically fit the sky dome, instead of showing it enlarged for visibility.");
  valueModifierHelp.put("AllPlanets3D Display", "Toggles showing the other planets in the sky.");
  valueModifierHelp.put("Sun3D Display Path", "Toggles showing the sun's own path arc across the sky.");
  valueModifierHelp.put("Sun3D Display Pattern", "Toggles showing the sun's own seasonal pattern (analemma) across the sky.");
  valueModifierHelp.put("Sun3D Display Surface", "Toggles showing the sun model's own solid surface.");
  valueModifierHelp.put("Sun3D Display Texture", "Toggles showing the sun model's own texture.");
  valueModifierHelp.put("Sun3D Fit In Sky Dome", "Toggles scaling the sun model to realistically fit the sky dome, instead of showing it enlarged for visibility.");
  valueModifierHelp.put("Celestial Magnification", "How much larger the sun/moon/planets are drawn than their true scale, so they stay visible in the sky dome.");

  // --- Camera ---
  valueModifierHelp.put("Current Camera Index", "Which camera, from the scene's own camera list, is currently active in the 3D viewport.");
  valueModifierHelp.put("Camera Clip Near", "The near clipping distance of the current camera - anything closer than this isn't drawn.");
  valueModifierHelp.put("Camera Clip Far", "The far clipping distance of the current camera - anything farther than this isn't drawn.");
  valueModifierHelp.put("Camera Display Frustum", "Toggles showing the selected camera's own view frustum (its field-of-view cone) in the viewport.");

  // --- Create3D display toggles (new/edited geometry, before it's grouped into faces/solids proper) ---
  valueModifierHelp.put("Create3D Display Vertices", "Toggles showing every point/vertex in the viewport.");
  valueModifierHelp.put("Create3D Display Edges", "Toggles showing every face's own edges in the viewport.");
  valueModifierHelp.put("Create3D Display Normals", "Toggles showing every face's own normal-direction lines in the viewport.");
  valueModifierHelp.put("Create3D Display Tessellation", "How finely faces are subdivided for display.");

  // --- Solar/solid impact (wind-load) studies ---
  valueModifierHelp.put("Impact Display Day", "Which day, within the study's own active date range, an impact result is shown for.");
  valueModifierHelp.put("SolarImpacts displayImage", "Toggles showing the solar-impact study's own result image.");
  valueModifierHelp.put("SolidImpacts displayImage", "Toggles showing the solid-impact (wind-load) study's own result image.");
  valueModifierHelp.put("SolarImpacts sectionType", "Toggles the solar-impact study's own section/cut-plane display (0 = off, 1 = on).");
  valueModifierHelp.put("SolidImpacts sectionType", "Toggles the solid-impact study's own section/cut-plane display (0 = off, 1 = on).");
  valueModifierHelp.put("Solid Impacts Grade", "The wind profile's own gradient height, used by the solid-impact (wind-load) study's power-law wind model.");
  valueModifierHelp.put("Solid Impacts Power", "The wind profile's own power-law exponent, used by the solid-impact (wind-load) study's wind model.");
  valueModifierHelp.put("Solid Impacts RotX", "The solid-impact study's own probe rotation around the X axis.");
  valueModifierHelp.put("Solid Impacts Z", "The solid-impact study's own probe height (Z position).");
  valueModifierHelp.put("Solid Impacts Position Step", "The step size used when nudging the solid-impact study's own probe position.");
  valueModifierHelp.put("Solid Impacts SizeX", "The solid-impact study's own probe width (X size) - scales the underlying section's corners proportionally to hit this value.");
  valueModifierHelp.put("Solid Impacts SizeY", "The solid-impact study's own probe depth (Y size).");
  valueModifierHelp.put("Solid Impacts X", "The solid-impact study's own probe X position.");
  valueModifierHelp.put("Solid Impacts Y", "The solid-impact study's own probe Y position.");
  valueModifierHelp.put("Solid Impacts Wind Speed", "The wind speed used by the solid-impact (wind-load) study.");
  valueModifierHelp.put("Solid Impacts Wind Direction", "The wind direction, in degrees, used by the solid-impact (wind-load) study.");
  valueModifierHelp.put("Solid Impacts Process Sub Divisions", "How finely the solid-impact study's own result mesh is subdivided when processing.");
  valueModifierHelp.put("SolidImpacts displayPoints", "Toggles showing the solid-impact study's own result points in the viewport.");
  valueModifierHelp.put("Solid Impacts Display Lines", "Toggles showing the solid-impact study's own result lines in the viewport.");

  // --- ColorScale controls, shared across many result layers. Index: -1
  // means none, otherwise which built-in color style maps the result's
  // values to colors; Direction: which end of that style's own gradient
  // is used/how it's traversed; Factor: a gain/contrast multiplier on
  // the mapping. The same 3-control group repeats for each dataset
  // below - this is what each repetition means for that dataset. ---
  valueModifierHelp.put("Study Active ColorScale Index", "Which built-in color style maps the study's active-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Study Active ColorScale Direction", "Which end of the active-solar colorscale's own gradient is used/how it's traversed.");
  valueModifierHelp.put("Study Active ColorScale Factor", "A gain/contrast multiplier on the active-solar colorscale's own value-to-color mapping.");
  valueModifierHelp.put("Study Passive ColorScale Index", "Which built-in color style maps the study's passive-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Study Passive ColorScale Direction", "Which end of the passive-solar colorscale's own gradient is used/how it's traversed.");
  valueModifierHelp.put("Study Passive ColorScale Factor", "A gain/contrast multiplier on the passive-solar colorscale's own value-to-color mapping.");
  valueModifierHelp.put("Statistical Ranges ColorScale Index", "Which built-in color style maps the statistical-ranges result values to colors (-1 = none).");
  valueModifierHelp.put("Statistical Ranges ColorScale Direction", "Which end of the statistical-ranges colorscale's own gradient is used/how it's traversed.");
  valueModifierHelp.put("Statistical Ranges ColorScale Factor", "A gain/contrast multiplier on the statistical-ranges colorscale's own value-to-color mapping.");
  valueModifierHelp.put("Probabilities ColorScale Index", "Which built-in color style maps the probabilities result values to colors (-1 = none).");
  valueModifierHelp.put("Probabilities ColorScale Direction", "Which end of the probabilities colorscale's own gradient is used/how it's traversed.");
  valueModifierHelp.put("Probabilities ColorScale Factor", "A gain/contrast multiplier on the probabilities colorscale's own value-to-color mapping.");
  valueModifierHelp.put("Faces Active ColorScale Index", "Which built-in color style maps faces' own active-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Faces Active ColorScale Direction", "Which end of faces' own active-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Faces Active ColorScale Factor", "A gain/contrast multiplier on faces' own active-solar colorscale mapping.");
  valueModifierHelp.put("Faces Passive ColorScale Index", "Which built-in color style maps faces' own passive-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Faces Passive ColorScale Direction", "Which end of faces' own passive-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Faces Passive ColorScale Factor", "A gain/contrast multiplier on faces' own passive-solar colorscale mapping.");
  valueModifierHelp.put("Sky3D Active ColorScale Index", "Which built-in color style maps the sky dome's own active-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Sky3D Active ColorScale Direction", "Which end of the sky dome's own active-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Sky3D Active ColorScale Factor", "A gain/contrast multiplier on the sky dome's own active-solar colorscale mapping.");
  valueModifierHelp.put("Sky3D Passive ColorScale Index", "Which built-in color style maps the sky dome's own passive-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Sky3D Passive ColorScale Direction", "Which end of the sky dome's own passive-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Sky3D Passive ColorScale Factor", "A gain/contrast multiplier on the sky dome's own passive-solar colorscale mapping.");
  valueModifierHelp.put("Sun3D Active ColorScale Index", "Which built-in color style maps the sun's own active-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Sun3D Active ColorScale Direction", "Which end of the sun's own active-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Sun3D Active ColorScale Factor", "A gain/contrast multiplier on the sun's own active-solar colorscale mapping.");
  valueModifierHelp.put("Sun3D Passive ColorScale Index", "Which built-in color style maps the sun's own passive-solar result values to colors (-1 = none).");
  valueModifierHelp.put("Sun3D Passive ColorScale Direction", "Which end of the sun's own passive-solar colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Sun3D Passive ColorScale Factor", "A gain/contrast multiplier on the sun's own passive-solar colorscale mapping.");
  valueModifierHelp.put("Solids ColorScale Index", "Which built-in color style maps solids' own result values to colors (-1 = none).");
  valueModifierHelp.put("Solids ColorScale Direction", "Which end of solids' own colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Solids ColorScale Factor", "A gain/contrast multiplier on solids' own colorscale mapping.");
  valueModifierHelp.put("Terrain ColorScale Index", "Which built-in color style maps the terrain's own result values to colors (-1 = none).");
  valueModifierHelp.put("Terrain ColorScale Direction", "Which end of the terrain's own colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Terrain ColorScale Factor", "A gain/contrast multiplier on the terrain's own colorscale mapping.");
  valueModifierHelp.put("Faces Area ColorScale Index", "Which built-in color style maps each face's own area to a color (-1 = none).");
  valueModifierHelp.put("Faces Area ColorScale Direction", "Which end of the faces-by-area colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Faces Area ColorScale Factor", "A gain/contrast multiplier on the faces-by-area colorscale mapping.");
  valueModifierHelp.put("Faces Phase Ratio ColorScale Index", "Which built-in color style maps each face's own phase-ratio value to a color (-1 = none).");
  valueModifierHelp.put("Faces Phase Ratio ColorScale Direction", "Which end of the faces-by-phase-ratio colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("Faces Phase Ratio ColorScale Factor", "A gain/contrast multiplier on the faces-by-phase-ratio colorscale mapping.");
  valueModifierHelp.put("WindFlows ColorScale Index", "Which built-in color style maps wind-flow result values to colors (-1 = none).");
  valueModifierHelp.put("WindFlows ColorScale Direction", "Which end of the wind-flow colorscale gradient is used/how it's traversed.");
  valueModifierHelp.put("WindFlows ColorScale Factor", "A gain/contrast multiplier on the wind-flow colorscale mapping.");

  valueModifierHelp.put("Opacity Percentage", "How transparent the current colorscale's own display is.");

  // --- Selection-scoped display toggles (shown only for whichever entity type is currently selected) ---
  valueModifierHelp.put("Group Display Pivot", "Toggles showing the selected group's own pivot point.");
  valueModifierHelp.put("Pivot Display Reference", "Toggles showing a reference marker at the pivot's own position.");
  valueModifierHelp.put("Group Display Box", "Toggles showing the selected group's own bounding box.");
  valueModifierHelp.put("Group Display Edges", "Toggles showing the selected group's own edges.");
  valueModifierHelp.put("Face Display Edges", "Toggles showing the selected face's own edges.");
  valueModifierHelp.put("Face Display Vertex Selection", "Toggles highlighting which of the selected face's own vertices are selected.");
  valueModifierHelp.put("Polyline Display Vertex Selection", "Toggles highlighting which of the selected polyline's own vertices are selected.");
  valueModifierHelp.put("Vertex Display Markers", "Toggles showing marker dots at every selected vertex.");
  valueModifierHelp.put("Polyline Display Vertices", "Toggles showing the selected polyline's own vertices.");
  valueModifierHelp.put("Model2DDisplay Bounds", "Toggles showing the selected Model2D entity's own bounding box.");
  valueModifierHelp.put("Model1DDisplay Bounds", "Toggles showing the selected Model1D (tree) entity's own bounding box.");
  valueModifierHelp.put("Solid Display Edges", "Toggles showing the selected solid's own edges.");
  valueModifierHelp.put("Section Display Edges", "Toggles showing the selected section's own edges.");
  valueModifierHelp.put("Terrain Display Vertices", "Toggles showing the terrain's own vertices when it's selected.");

  // --- Study results display/plotting ---
  valueModifierHelp.put("Plot Layout Index", "Which layout/arrangement the study's own results plot uses.");
  valueModifierHelp.put("Sonification Hour Interval", "The spacing (in hours, 1-4) between the columns swept by Layout 9's piano-roll and the MIDI/MusicXML sonification export - 1 sonifies every hour, 4 (the default) every fourth hour.");
  valueModifierHelp.put("Vertical Unit Scale", "A scale factor applied to the current layer's own vertical (value) axis in the results plot.");
  valueModifierHelp.put("Show Raw Lines", "Toggles showing the raw, unprocessed sampled-day lines in the results plot.");
  valueModifierHelp.put("Show Statistical Ranges", "Toggles showing shaded statistical-range bands in the results plot.");
  valueModifierHelp.put("Show Statistics", "Toggles showing the results plot's own summary/normal lines.");
  valueModifierHelp.put("Show Probabilities", "Toggles showing probability-distribution lines in the results plot.");
  valueModifierHelp.put("Probability Width Interval", "The spacing (in hours, 1-24) of the results plot's own probability grid along the time axis.");
  valueModifierHelp.put("Probability Height Interval", "The spacing of the results plot's own probability grid along the value axis.");
  valueModifierHelp.put("Interpolation Weight", "A blend weight used to interpolate the displayed value between two time steps or data sources.");

  // --- World/scene scale and miscellaneous ---
  valueModifierHelp.put("World Scale", "The overall scale factor applied to the whole 3D scene.");
  valueModifierHelp.put("Face To Section Lift", "How far a face is lifted above its own plane when converting it into a section (\"Face >> Section\").");
  valueModifierHelp.put("Climate Based Solar Forecast", "Toggles whether the active-solar study uses a climate-based forecast instead of its usual sample data.");
  valueModifierHelp.put("Climate Based Weather Forecast", "Which climate-based weather forecast mode the study uses instead of its usual sample data.");
  valueModifierHelp.put("Develop Layer Option", "Which of the built-in options is used when developing (unfolding) the current layer flat.");
  valueModifierHelp.put("Develop Layer Interval", "The granularity used when developing (unfolding) the current layer flat.");
  valueModifierHelp.put("Develop Layer Angle Inclination", "The tilt angle (0-90 deg) of the plane the current layer is developed (unfolded) relative to.");
  valueModifierHelp.put("Develop Layer Angle Orientation", "The compass/azimuth angle (0-360 deg) of the plane the current layer is developed (unfolded) relative to.");
  valueModifierHelp.put("Current Data Source", "Which data source is currently active.");
  valueModifierHelp.put("Impact Layer Index", "Which of the study's own impact-result layers is currently shown.");

  // --- Exporting (OBJ/similar mesh export) ---
  valueModifierHelp.put("Raw Lines Exporter", "Toggles including raw-line data when exporting the study's own results.");
  valueModifierHelp.put("Normal Lines Exporter", "Toggles including the results plot's own summary/normal lines when exporting.");
  valueModifierHelp.put("Probabilities Exporter", "Toggles including probability-distribution data when exporting the study's own results.");
  valueModifierHelp.put("Exporter Scale", "The scale factor applied to geometry when exporting it to a file.");
  valueModifierHelp.put("Exporter Yaxis Up", "Toggles whether the exported file uses Y-up (instead of Z-up) as its vertical axis convention.");
  valueModifierHelp.put("Exporter Precision Vertex", "How many decimal places are kept for vertex coordinates when exporting.");
  valueModifierHelp.put("Exporter Precision Vertex Texture", "How many decimal places are kept for texture coordinates when exporting.");
  valueModifierHelp.put("Exporter Maintain Polygons", "Toggles keeping the original polygon structure when exporting, instead of triangulating everything.");
  valueModifierHelp.put("Exporter Material Library", "Toggles writing a companion material-library file alongside the exported geometry.");
  valueModifierHelp.put("Exporter Double Sided", "Toggles marking exported faces as double-sided (visible from both sides).");
  valueModifierHelp.put("Exporter Extra Params", "Toggles including each entity's own extra/custom parameters when exporting.");
  valueModifierHelp.put("Exporter ColorScale Resolution", "How many color steps a colorscale is sampled into when baking it into an exported file.");

  // --- One-shot capture/recording actions ---
  valueModifierHelp.put("Record Solid Impact in JPG", "Toggles saving the solid-impact (wind-load) study's own result image as a JPG file.");
  valueModifierHelp.put("Record Solid Impact In PDF", "Toggles saving the solid-impact (wind-load) study's own result as a PDF file.");
  valueModifierHelp.put("Record Solar Analysis in JPG", "Toggles saving the solar-impact study's own result image as a JPG file.");

  // --- Schedule tab: script-only, no UI spinner (see valueModifier.pde's
  // own comment on selectActivityIndex()/selectWbsNodeIndex() - the
  // Schedule tab's explorer is click-based, not spinner-based, so
  // neither of these ever draws as a widget; they only ever run as a
  // script/command-line action) ---
  valueModifierHelp.put("Select Activity", "Selects a Schedule-tab Activity by its index. Script/command-line only - no UI spinner is wired up for this one.");
  valueModifierHelp.put("Select WBS", "Selects a Schedule-tab work-breakdown-structure (WBS) node by its index. Script/command-line only - no UI spinner is wired up for this one.");
}

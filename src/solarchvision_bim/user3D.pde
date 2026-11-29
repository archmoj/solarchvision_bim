class User3D {

  final static String CLASS_STAMP = "user3D";

  int creatorMaterial = 7; //0;
  int creatorTessellation = 0;
  int creatorLayer = 0;
  int creatorVisibility = 1; // 1: view 0: hide -1:freeze
  int creatorWeight = 0;
  int creatorClosed = 0;

  float creatorLength = 10;
  float creatorWidth = 10;
  float creatorHeight = 10;
  float creatorVolume = 0; //3000;
  float creatorOrientation = 0; // 360: viewport angle
  float creatorSuperellipsoidPowerX = CubePower;
  float creatorSuperellipsoidPowerY = CubePower;
  float creatorSuperellipsoidPowerZ = CubePower;
  float creatorUniformSuperellipsoidPower = 8;
  int creatorRandomSuperellipsoidPower = 0;

  // Each of Create's own Box/Octahedron/Sphere/Cylinder/Cushion menu
  // items used to stamp a fixed power triple straight over the 3 shared
  // fields just above on every click - fine for the ordinary case, but
  // it meant any hand edit to one shape's own powers (via Properties >
  // Defaults, or via Geometry > Solids' own generic creatorSuperellipsoidPower*
  // fields just before arming) got silently overwritten the moment that
  // shape's menu item ran again, and switching shapes back and forth
  // lost each one's own edit entirely - there was nowhere for a
  // per-shape customization to persist. These 5 fields are that
  // per-shape memory: each starts at that shape's own classic preset
  // (matching the literals UI_setTo_Create_Box()/Octahedron()/Sphere()/
  // Cylinder()/Cushion() - uiSetTo.pde - used to hardcode), stays
  // user-editable independently of the other 4, and is what those
  // functions now copy into the shared creatorSuperellipsoidPowerX/Y/Z
  // triple (via armCreateSuperOBJ(px, py, pz)) when arming the tool,
  // instead of a hardcoded literal.
  float creatorBoxPowerX = CubePower;
  float creatorBoxPowerY = CubePower;
  float creatorBoxPowerZ = CubePower;
  float creatorOctahedronPowerX = 1;
  float creatorOctahedronPowerY = 1;
  float creatorOctahedronPowerZ = 1;
  float creatorSpherePowerX = 2;
  float creatorSpherePowerY = 2;
  float creatorSpherePowerZ = 2;
  float creatorCylinderPowerX = 2;
  float creatorCylinderPowerY = 2;
  float creatorCylinderPowerZ = CubePower;
  float creatorCushionPowerX = CubePower;
  float creatorCushionPowerY = CubePower;
  float creatorCushionPowerZ = 2;
  int creatorSphereDegree = 4;
  int creatorCylinderDegree = 24;
  int creatorConeDegree = 24;
  int creatorPolygonDegree = 6;
  int creatorParametricTypeIndex = 1;
  float creatorTorusOuterRadius = 1; // the ring's own farthest reach from center - only read by add_ParametricSurface's own n==7 (Torus) preset. Replaces the old creatorTorusRatio (minor:major ratio, major fixed at 1) - together with creatorTorusInnerRadius below (1/0.5, majorRadius=0.75, tubeRadius=0.25), this brings Torus's own width/depth down to the same nominal 6x6 box every other parametric preset now lands in (the 1.5/0.5 pair this replaced reproduced the old k=0.5 ring exactly, but rendered 9x9, noticeably oversized next to the rest).
  float creatorTorusInnerRadius = 0; // the ring's own hole edge, the closest the tube ever comes to center - only read by add_ParametricSurface's own n==7 (Torus) preset. 0 is a "horn torus" (the hole closes to a point, tubeRadius=majorRadius=outer/2) rather than a collapsed tube - paired with creatorTorusOuterRadius=1 above, that's majorRadius=0.5, tubeRadius=0.5, landing Torus's own width/depth/height at 6/6/3.
  int creatorParametricStepsU = 36; // u/v grid resolution - shared across every add_ParametricSurface preset (n=0..7, Torus included), not per-shape
  int creatorParametricStepsV = 36;

  // --- add_ParametricSurface's own per-shape constants (create3D.pde),
  // promoted from hardcoded locals to editable creator defaults - each
  // one read by exactly the shape(s) named, same "lives as its own field
  // regardless of which n is selected" idea as creatorTorusOuterRadius/creatorTorusInnerRadius above.
  // Hyperboloid of Revolution and Catenoid used to share ONE height-scale
  // constant, and Tractricoid and Dini's Surface used to share ONE
  // t-max constant - each pair is given its own independent field here
  // instead, so editing one shape's spinner never silently changes the
  // other's.
  float creatorParaboloidDomeDepthScale = 2; // n==9 "Paraboloid Dome" only
  float creatorHyperboloidHeightScale = 0.5; // n==10 "Hyperboloid of Revolution" only - brought down from the shape's original default of 2 (and an intermediate 1) so its width/depth (r reaches sqrt(1.25)=1.118x the nominal half-extent at this value, down from sqrt(5)=2.236x) sit much closer to the nominal dx/dy box, trading away some of its former height to get there.
  float creatorHelicoidTurns = 2; // n==11 "Helicoid" only
  float creatorCatenoidHeightScale = 0.5; // n==12 "Catenoid" only - brought down from the shape's original default of 2 (and an intermediate 1) so its width/depth (r=cosh(0.5)=1.128x the nominal half-extent at this value, down from cosh(2)=3.76x) sit much closer to the nominal dx/dy box, trading away some of its former height to get there.
  float creatorTractricoidTMax = 1.9612; // n==14 "Tractricoid" only - brought down from 2, which left the raw z range at t-tanh(t)=1.036 (height 3.108) instead of the usual 1.0 (height 3.0) every other shape in this height class reaches exactly; this value is the root of t-tanh(t)=1.
  float creatorScherkHalfWidth = 0.38 * PI; // n==16 "Scherk's Surface" only - brought down from 0.45*PI (closer to the true pole, where z blows up), which made the shape's own height reach nearly double the nominal dz box; this value keeps height right at the nominal box instead.
  float creatorDiniTMax = 1.9612; // n==17 "Dini's Surface" only - same corrected value as creatorTractricoidTMax above (its own independent field, same t-tanh(t) term), bringing its base height contribution down to the same 1.0 raw range; the twist term on top of it (creatorDiniTwistPitch) is untouched, so this shape still ends up taller than a plain Tractricoid - that's its own signature climb, not something to flatten away.
  float creatorDiniTwistPitch = 0.2; // n==17 "Dini's Surface" only
  float creatorSeashellTurns = 2.5; // n==18 "Seashell" only
  float creatorSeashellGrowth = 4; // n==18 "Seashell" only - no longer tied to the shell's own final size (creatorSeashellOuterRadius/creatorSeashellInnerRadius below now set that directly, the same way Torus's own radii do) - purely the log-spiral's own curvature knob now: how convex the ramp from the pointed apex (u=-1) up to the full-size opening (u=+1) is. Still needs to stay above 1 - at exactly 1 the ramp degenerates to a plain linear growth (handled as its own special case below, not a crash), and below 1 the spiral would shrink back down on its way out instead of growing.
  float creatorSeashellHeightScale = 0.76; // n==18 "Seashell" only - how much the spiral climbs in z, scaled by the same 0 (apex) .. 1 (opening) ramp as the radii below, rather than the old (R-1) term (whose own range topped out at just creatorSeashellGrowth-1, a tiny number) - this value is accordingly much smaller than the old default (4.75) for the same ~3.0 nominal height.
  float creatorSeashellOuterRadius = 1.2; // n==18 "Seashell" only - the ring's own farthest reach from center, reached at the outermost coil (u=+1, the body whorl's own opening) - ramped down to 0 at the innermost coil (u=-1, the pointed spire/apex), same "majorRadius+tubeRadius" idea as creatorTorusOuterRadius above, just scaled by the growth ramp along the way instead of being constant. Replaces the old creatorSeashellTubeRatio (a fraction of a centerline radius that itself never reached 0, so the apex was a small ring, not a true point).
  float creatorSeashellInnerRadius = 0.72; // n==18 "Seashell" only - the ring's own hole edge at the outermost coil (u=+1) - together with creatorSeashellOuterRadius above (1.2/0.72, majorRadius=0.96, tubeRadius=0.24 at the opening), both radii - and so the tube itself - shrink to 0 together at the apex (u=-1), bringing the shell to an actual point there the way Torus's own creatorTorusInnerRadius=0 brings its hole to one.

  // --- a second tier of the same promotion above, for 4 shapes whose own
  // constants used to be bare, unnamed inline literals rather than
  // top-of-function named locals - same "own field regardless of which n
  // is selected" idea. Conoid's own lineY/archY used to be one fixed
  // symmetric pair (-1/+1) - given two independent fields here instead
  // of one shared "span", so an asymmetric rail/arch separation becomes
  // possible too.
  float creatorDomeFrequency = 0.5; // n==1 "Dome Surface" only - cosine frequency multiplier
  float creatorEggCrateAmplitude = 0.5; // n==2 "Egg-Crate Surface" only - bump-height amplitude scale
  float creatorMonkeySaddleCoefficient = 1; // n==15 "Monkey Saddle" only - the u*v^2 term's own coefficient; brought down from 3, which pushed the global z extreme onto the u*v^2 term (height reaching nearly double the nominal dz box) - at 1 (and anywhere up to ~1.89) the u^3 term alone already sets the global extreme, so height sits right at the nominal box instead, with the monkey-saddle shape (3 ridges/3 valleys) unchanged in kind.
  float creatorConoidLineY = -1; // n==13 "Conoid" only - the straight rail's own y position
  float creatorConoidArchY = 1; // n==13 "Conoid" only - the vertical arch's own y position

  // --- a third tier: 3 more parametric-surface presets (n==19/20/21),
  // added after the 18 above - same "own field regardless of which n is
  // selected" idea throughout.
  float creatorTorusKnotP = 2; // n==19 "Torus Knot" only - how many times the knot winds around the main (toroidal) axis as its own parameter sweeps one full turn
  float creatorTorusKnotQ = 3; // n==19 "Torus Knot" only - how many times the knot winds through the hole (poloidal) over that same turn - together with creatorTorusKnotP above, (p,q)=(2,3) is the classic trefoil knot; any coprime integer pair traces a single closed knot, a non-coprime pair traces a multi-strand link instead
  float creatorTorusKnotOuterRadius = 0.75; // n==19 "Torus Knot" only - the knot's own centerline path farthest reach from the main axis, same "outer radius" idea as creatorTorusOuterRadius above, just describing the path the tube is swept along rather than the tube itself - settled on this 3:2:1 outer:inner:tube ratio (0.75/0.5/0.25) after comparing it against the original 1.2/0.6/0.18 (same ratio, just scaled up) and an intermediate thinner-tube 0.87/0.435/0.1305 fit: this one reads as a visibly chunkier, more legible knot (the three trefoil lobes stand out clearly) while still landing exactly at the nominal 6x6 box on its own (x reaches exactly 1.00x the nominal half-extent, y and z both land under it), no further scaling needed
  float creatorTorusKnotInnerRadius = 0.5; // n==19 "Torus Knot" only - the knot's own centerline path closest approach to the main axis, same "inner radius" idea as creatorTorusInnerRadius above - see creatorTorusKnotOuterRadius above for why this particular 0.75/0.5/0.25 triple was chosen
  float creatorTorusKnotTubeRadius = 0.25; // n==19 "Torus Knot" only - the actual solid thickness of the knotted strand itself, swept perpendicular to the path described by the two radii above - independent of them, the same way creatorSeashellHeightScale is independent of creatorSeashellOuterRadius/InnerRadius - see creatorTorusKnotOuterRadius above for why this particular 0.75/0.5/0.25 triple was chosen
  float creatorSupertoroidOuterRadius = 1; // n==20 "Supertoroid" only - same meaning as creatorTorusOuterRadius above; at the default roundness values below (1/1) Supertoroid IS exactly Torus (same default 1/0 outer/inner pairing too) - the superellipse exponents below are what generalizes it away from a plain circular profile
  float creatorSupertoroidInnerRadius = 0; // n==20 "Supertoroid" only - same meaning as creatorTorusInnerRadius above
  float creatorSupertoroidTubeRoundness = 1; // n==20 "Supertoroid" only - the tube (minor/cross-section) profile's own superellipse exponent - 1 is a plain circle (ordinary Torus), below 1 squares the tube off, above 1 pinches it toward a 4-pointed star
  float creatorSupertoroidRingRoundness = 1; // n==20 "Supertoroid" only - the ring (major/toroidal) profile's own superellipse exponent - same roles as creatorSupertoroidTubeRoundness above, applied to the ring's own footprint instead of the tube's cross-section
  float creatorEnneperExtent = 0.735; // n==21 "Enneper Surface" only - how far the classic Enneper-Weierstrass parameters (themselves unbounded, growing cubically) are allowed to run before being remapped onto this shape's own -1..1 u/v domain - small values stay a gentle saddle, larger values (beyond roughly 1.5) fold into the self-intersecting ruffles the surface is known for - brought down from an original 1.8 (which, growing cubically, put the shape's own width/depth at 5.7x the nominal 6x6 box - visibly huge next to every other parametric preset) so the shape's own width/depth sits right at the nominal box (reaches 1.00x the nominal half-extent) instead, the same bounding-box-fit idea as creatorTorusOuterRadius/creatorSeashellOuterRadius above, at the cost of a gentler, less self-intersecting ruffle by default

  int creatorPersonTypeIndex = 0;
  int creatorPlantTypeIndex = 0;

  int creatorModel1DTypeIndex = 0;
  int creatorModel1DDegreeMax = 8;
  int creatorModel1DSeed = -1; // -1:random, 0-99 choice
  float creatorModel1DTrunkSize = 1;
  float creatorModel1DLeafSize = 0.2;

  float creatorModel1DBranchTilt = 60.0;
  float creatorModel1DBranchTwist = 137.5; //golden angle ratio
  float creatorModel1DBranchRatio = 0.8;
  float creatorModel1DTreeBase = 2.0;





  int creatorMeshOrSolidMode = 0; // 0:Mesh 1:Solid
  int creatorSnapModeIndex = 0;

  int modifierTessellateRows = 3;
  int modifierTessellateColumns = 2;
  float tileEdgeSize = 1.0; // 1 = 1m - shared edge length for Square/Hexagon/Equilateral Tiling
  float tileRotation = 0; // degrees, on top of the default alignment to the face's own first edge
  float tileStarSpikeAngle = 0; // degrees ABOVE each tile shape's own self-intersection floor (not a raw notch angle), signed: exactly 0 (the default) disables the star transform entirely; a positive value puts the star's spikes at each tile's own corners (bigger magnitude is blunter, 0 is the sharpest valid star for that shape); a negative value puts the spikes at the middle of each edge instead (corners become the notches), with the SAME sharpness-at-a-given-magnitude reading as the positive side; see appendStarTransform_UV()'s own comment for why this is one signed float instead of a separate on/off switch plus a mode toggle
  float modifierOpeningDepth = 1; // 1 = 1m
  float modifierOpeningArea = 0.25; //0-1, 0.25: 25% of the face area (i.e. for parallel openings)
  float modifierOpeningDeviation = 0.5; //0-1, 0.5: middle of the face edge (could be applied in rotated openning)
  float modifierOffsetAmount = 1.0; // 1 = 1m
  float modifierInsetDepth = 0.1; // 0.1 = 10cm inward, in-plane, from every edge
  float modifierRelaxAmount = 0.5; // 0-1, 0 = no change, 1 = each vertex fully snaps to its own neighbors' average position
  float modifierSkewXY = 0; // shear factor: offsets X by this much per 1m of Y, relative to the selection's own bounding-box center
  float modifierSkewXZ = 0; // shear factor: offsets X by this much per 1m of Z, relative to the selection's own bounding-box center
  float modifierSkewYZ = 0; // shear factor: offsets Y by this much per 1m of Z, relative to the selection's own bounding-box center
  float modifierTwistX = 0; // degrees of rotation around X, per 1m of X offset from the selection's own bounding-box center
  float modifierTwistY = 0; // degrees of rotation around Y, per 1m of Y offset from the selection's own bounding-box center
  float modifierTwistZ = 0; // degrees of rotation around Z, per 1m of Z offset from the selection's own bounding-box center
  float modifierBendXY = 0; // degrees of circular-arc bend in X, per 1m of Y offset from the selection's own bounding-box center
  float modifierBendXZ = 0; // degrees of circular-arc bend in X, per 1m of Z offset from the selection's own bounding-box center
  float modifierBendYZ = 0; // degrees of circular-arc bend in Y, per 1m of Z offset from the selection's own bounding-box center
  float modifierPassiveSolarTouchStep = 0.25; // meters moved in or out per run of Passive Solar Touch Selected Vertices
  float modifierPassiveSolarTouchAngle = 45; // degrees - a vertex whose own surrounding faces' normals diverge by more than this (not coplanar enough) is treated as an edge/corner and left untouched
  float modifierPassiveSolarInsetDepth = 0.125; // 0.125 = 12.5cm inward, in-plane, from every edge of a face Passive Solar Inset recesses - its own dedicated value, deliberately different from modifierInsetDepth above, so tuning one doesn't retune the other
  float modifierPassiveSolarInsetStep = 0.25; // meters the new inner face is pushed inward along the face's own normal, away from the sun - matches modifierPassiveSolarTouchStep's own default
  float modifierWeldThreshold = 0.1;
  float modifierCorrugateBumpAmount = 0.25; // Corrugate Selected Faces - a FRACTION of each vertex's own local quad size (not a flat world-unit offset) moved along its averaged normal, one way or the other depending on which half of the pattern it falls in; can be negative; a vertex that ends up a diagonal "hub" is left in place regardless

  float exporterScale = 1.0; //0.001; // 0.001: 1km --> 1
  int exporterYaxisUp = 1; //1; // 1: to fit in Unity3D

  int exporterPrecisionVertex = 6;
  int exporterPrecisionVertexTexture = 4;
  int exporterMaintainPolygons = 1; // 0: Exports each group3D to different individual faces, 1: Exports group3D to group3D

  boolean exporterMaterialLibrary = true;
  boolean exporterDoubleSided = true;
  boolean exporterExtraParams = true; // write-side mirror of importExtraParams (fileSelected.pde) - gates whether any exporter writes extraParams out at all; see exportGeojson.pde's/exportDxf.pde's/exportShapefile.pde's own "Properties"/header comments for what each format actually does with it
  int exporterColorScaleResolution = 256;

  int currentTool = UITASK.zoom_Orbit_Pan;
  int targetAxisIndex = 0; // 0-1
  int toolParameterModifier = 0; //to modify objects with several parameters e.g. allModel1Ds

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);

    XML_setInt(parent, "creatorMaterial", this.creatorMaterial);
    XML_setInt(parent, "creatorTessellation", this.creatorTessellation);
    XML_setInt(parent, "creatorLayer", this.creatorLayer);
    XML_setInt(parent, "creatorVisibility", this.creatorVisibility);
    XML_setInt(parent, "creatorWeight", this.creatorWeight);
    XML_setInt(parent, "creatorClosed", this.creatorClosed);

    XML_setFloat(parent, "creatorLength", this.creatorLength);
    XML_setFloat(parent, "creatorWidth", this.creatorWidth);
    XML_setFloat(parent, "creatorHeight", this.creatorHeight);
    XML_setFloat(parent, "creatorVolume", this.creatorVolume);
    XML_setFloat(parent, "creatorOrientation", this.creatorOrientation);
    XML_setFloat(parent, "creatorSuperellipsoidPowerX", this.creatorSuperellipsoidPowerX);
    XML_setFloat(parent, "creatorSuperellipsoidPowerY", this.creatorSuperellipsoidPowerY);
    XML_setFloat(parent, "creatorSuperellipsoidPowerZ", this.creatorSuperellipsoidPowerZ);
    XML_setFloat(parent, "creatorUniformSuperellipsoidPower", this.creatorUniformSuperellipsoidPower);
    XML_setInt(parent, "creatorRandomSuperellipsoidPower", this.creatorRandomSuperellipsoidPower);
    XML_setFloat(parent, "creatorBoxPowerX", this.creatorBoxPowerX);
    XML_setFloat(parent, "creatorBoxPowerY", this.creatorBoxPowerY);
    XML_setFloat(parent, "creatorBoxPowerZ", this.creatorBoxPowerZ);
    XML_setFloat(parent, "creatorOctahedronPowerX", this.creatorOctahedronPowerX);
    XML_setFloat(parent, "creatorOctahedronPowerY", this.creatorOctahedronPowerY);
    XML_setFloat(parent, "creatorOctahedronPowerZ", this.creatorOctahedronPowerZ);
    XML_setFloat(parent, "creatorSpherePowerX", this.creatorSpherePowerX);
    XML_setFloat(parent, "creatorSpherePowerY", this.creatorSpherePowerY);
    XML_setFloat(parent, "creatorSpherePowerZ", this.creatorSpherePowerZ);
    XML_setFloat(parent, "creatorCylinderPowerX", this.creatorCylinderPowerX);
    XML_setFloat(parent, "creatorCylinderPowerY", this.creatorCylinderPowerY);
    XML_setFloat(parent, "creatorCylinderPowerZ", this.creatorCylinderPowerZ);
    XML_setFloat(parent, "creatorCushionPowerX", this.creatorCushionPowerX);
    XML_setFloat(parent, "creatorCushionPowerY", this.creatorCushionPowerY);
    XML_setFloat(parent, "creatorCushionPowerZ", this.creatorCushionPowerZ);
    XML_setInt(parent, "creatorSphereDegree", this.creatorSphereDegree);
    XML_setInt(parent, "creatorCylinderDegree", this.creatorCylinderDegree);
    XML_setInt(parent, "creatorConeDegree", this.creatorConeDegree);
    XML_setInt(parent, "creatorPolygonDegree", this.creatorPolygonDegree);
    XML_setInt(parent, "creatorParametricTypeIndex", this.creatorParametricTypeIndex);
    XML_setFloat(parent, "creatorTorusOuterRadius", this.creatorTorusOuterRadius);
    XML_setFloat(parent, "creatorTorusInnerRadius", this.creatorTorusInnerRadius);
    XML_setInt(parent, "creatorParametricStepsU", this.creatorParametricStepsU);
    XML_setInt(parent, "creatorParametricStepsV", this.creatorParametricStepsV);
    XML_setFloat(parent, "creatorParaboloidDomeDepthScale", this.creatorParaboloidDomeDepthScale);
    XML_setFloat(parent, "creatorHyperboloidHeightScale", this.creatorHyperboloidHeightScale);
    XML_setFloat(parent, "creatorHelicoidTurns", this.creatorHelicoidTurns);
    XML_setFloat(parent, "creatorCatenoidHeightScale", this.creatorCatenoidHeightScale);
    XML_setFloat(parent, "creatorTractricoidTMax", this.creatorTractricoidTMax);
    XML_setFloat(parent, "creatorScherkHalfWidth", this.creatorScherkHalfWidth);
    XML_setFloat(parent, "creatorDiniTMax", this.creatorDiniTMax);
    XML_setFloat(parent, "creatorDiniTwistPitch", this.creatorDiniTwistPitch);
    XML_setFloat(parent, "creatorSeashellTurns", this.creatorSeashellTurns);
    XML_setFloat(parent, "creatorSeashellGrowth", this.creatorSeashellGrowth);
    XML_setFloat(parent, "creatorSeashellHeightScale", this.creatorSeashellHeightScale);
    XML_setFloat(parent, "creatorSeashellOuterRadius", this.creatorSeashellOuterRadius);
    XML_setFloat(parent, "creatorSeashellInnerRadius", this.creatorSeashellInnerRadius);
    XML_setFloat(parent, "creatorDomeFrequency", this.creatorDomeFrequency);
    XML_setFloat(parent, "creatorEggCrateAmplitude", this.creatorEggCrateAmplitude);
    XML_setFloat(parent, "creatorMonkeySaddleCoefficient", this.creatorMonkeySaddleCoefficient);
    XML_setFloat(parent, "creatorConoidLineY", this.creatorConoidLineY);
    XML_setFloat(parent, "creatorConoidArchY", this.creatorConoidArchY);
    XML_setFloat(parent, "creatorTorusKnotP", this.creatorTorusKnotP);
    XML_setFloat(parent, "creatorTorusKnotQ", this.creatorTorusKnotQ);
    XML_setFloat(parent, "creatorTorusKnotOuterRadius", this.creatorTorusKnotOuterRadius);
    XML_setFloat(parent, "creatorTorusKnotInnerRadius", this.creatorTorusKnotInnerRadius);
    XML_setFloat(parent, "creatorTorusKnotTubeRadius", this.creatorTorusKnotTubeRadius);
    XML_setFloat(parent, "creatorSupertoroidOuterRadius", this.creatorSupertoroidOuterRadius);
    XML_setFloat(parent, "creatorSupertoroidInnerRadius", this.creatorSupertoroidInnerRadius);
    XML_setFloat(parent, "creatorSupertoroidTubeRoundness", this.creatorSupertoroidTubeRoundness);
    XML_setFloat(parent, "creatorSupertoroidRingRoundness", this.creatorSupertoroidRingRoundness);
    XML_setFloat(parent, "creatorEnneperExtent", this.creatorEnneperExtent);
    XML_setInt(parent, "creatorPersonTypeIndex", this.creatorPersonTypeIndex);
    XML_setInt(parent, "creatorPlantTypeIndex", this.creatorPlantTypeIndex);

    XML_setInt(parent, "creatorModel1DTypeIndex", this.creatorModel1DTypeIndex);
    XML_setInt(parent, "creatorModel1DDegreeMax", this.creatorModel1DDegreeMax);
    XML_setInt(parent, "creatorModel1DSeed", this.creatorModel1DSeed);
    XML_setFloat(parent, "creatorModel1DTrunkSize", this.creatorModel1DTrunkSize);
    XML_setFloat(parent, "creatorModel1DLeafSize", this.creatorModel1DLeafSize);

    XML_setInt(parent, "creatorMeshOrSolidMode", this.creatorMeshOrSolidMode);
    XML_setInt(parent, "creatorSnapModeIndex", this.creatorSnapModeIndex);

    XML_setInt(parent, "modifierTessellateRows", this.modifierTessellateRows);
    XML_setInt(parent, "modifierTessellateColumns", this.modifierTessellateColumns);
    XML_setFloat(parent, "tileEdgeSize", this.tileEdgeSize);
    XML_setFloat(parent, "tileRotation", this.tileRotation);
    XML_setFloat(parent, "tileStarSpikeAngle", this.tileStarSpikeAngle);
    XML_setFloat(parent, "modifierOpeningDepth", this.modifierOpeningDepth);
    XML_setFloat(parent, "modifierOpeningArea", this.modifierOpeningArea);
    XML_setFloat(parent, "modifierOpeningDeviation", this.modifierOpeningDeviation);
    XML_setFloat(parent, "modifierPassiveSolarTouchStep", this.modifierPassiveSolarTouchStep);
    XML_setFloat(parent, "modifierPassiveSolarTouchAngle", this.modifierPassiveSolarTouchAngle);
    XML_setFloat(parent, "modifierPassiveSolarInsetDepth", this.modifierPassiveSolarInsetDepth);
    XML_setFloat(parent, "modifierPassiveSolarInsetStep", this.modifierPassiveSolarInsetStep);
    XML_setFloat(parent, "modifierWeldThreshold", this.modifierWeldThreshold);
    XML_setFloat(parent, "modifierCorrugateBumpAmount", this.modifierCorrugateBumpAmount);
    XML_setFloat(parent, "modifierOffsetAmount", this.modifierOffsetAmount);
    XML_setFloat(parent, "modifierInsetDepth", this.modifierInsetDepth);
    XML_setFloat(parent, "modifierRelaxAmount", this.modifierRelaxAmount);
    XML_setFloat(parent, "modifierSkewXY", this.modifierSkewXY);
    XML_setFloat(parent, "modifierSkewXZ", this.modifierSkewXZ);
    XML_setFloat(parent, "modifierSkewYZ", this.modifierSkewYZ);
    XML_setFloat(parent, "modifierTwistX", this.modifierTwistX);
    XML_setFloat(parent, "modifierTwistY", this.modifierTwistY);
    XML_setFloat(parent, "modifierTwistZ", this.modifierTwistZ);
    XML_setFloat(parent, "modifierBendXY", this.modifierBendXY);
    XML_setFloat(parent, "modifierBendXZ", this.modifierBendXZ);
    XML_setFloat(parent, "modifierBendYZ", this.modifierBendYZ);

    XML_setFloat(parent, "exporterScale", this.exporterScale);
    XML_setInt(parent, "exporterYaxisUp", this.exporterYaxisUp);
    XML_setInt(parent, "exporterPrecisionVertex", this.exporterPrecisionVertex);
    XML_setInt(parent, "exporterPrecisionVertexTexture", this.exporterPrecisionVertexTexture);
    XML_setInt(parent, "exporterMaintainPolygons", this.exporterMaintainPolygons);
    XML_setBoolean(parent, "exporterMaterialLibrary", this.exporterMaterialLibrary);
    XML_setBoolean(parent, "exporterDoubleSided", this.exporterDoubleSided);
    XML_setBoolean(parent, "exporterExtraParams", this.exporterExtraParams);
    XML_setInt(parent, "exporterColorScaleResolution", this.exporterColorScaleResolution);

    XML_setInt(parent, "currentTool", this.currentTool);
    XML_setInt(parent, "targetAxisIndex", this.targetAxisIndex);
    XML_setInt(parent, "toolParameterModifier", this.toolParameterModifier);
  }


  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    this.creatorMaterial = XML_getInt(parent, "creatorMaterial");
    this.creatorTessellation = XML_getInt(parent, "creatorTessellation");
    this.creatorLayer = XML_getInt(parent, "creatorLayer");
    this.creatorVisibility = XML_getInt(parent, "creatorVisibility");
    this.creatorWeight = XML_getInt(parent, "creatorWeight");
    this.creatorClosed = XML_getInt(parent, "creatorClosed");

    this.creatorLength = XML_getFloat(parent, "creatorLength");
    this.creatorWidth = XML_getFloat(parent, "creatorWidth");
    this.creatorHeight = XML_getFloat(parent, "creatorHeight");
    this.creatorVolume = XML_getFloat(parent, "creatorVolume");
    this.creatorOrientation = XML_getFloat(parent, "creatorOrientation");

    this.creatorSuperellipsoidPowerX = XML_getFloat(parent, "creatorSuperellipsoidPowerX");
    this.creatorSuperellipsoidPowerY = XML_getFloat(parent, "creatorSuperellipsoidPowerY");
    this.creatorSuperellipsoidPowerZ = XML_getFloat(parent, "creatorSuperellipsoidPowerZ");
    this.creatorUniformSuperellipsoidPower = XML_getFloat(parent, "creatorUniformSuperellipsoidPower");
    this.creatorRandomSuperellipsoidPower = XML_getInt(parent, "creatorRandomSuperellipsoidPower");
    // Explicit, per-shape fallback defaults (not the bare XML_getFloat()
    // overload's own silent 0) for a save file written before these 5
    // fields existed - 0 is not a sane superquadric power for any of
    // them, so each falls back to that shape's own classic preset,
    // matching this field's own constructor default above.
    this.creatorBoxPowerX = XML_getFloat(parent, "creatorBoxPowerX", CubePower);
    this.creatorBoxPowerY = XML_getFloat(parent, "creatorBoxPowerY", CubePower);
    this.creatorBoxPowerZ = XML_getFloat(parent, "creatorBoxPowerZ", CubePower);
    this.creatorOctahedronPowerX = XML_getFloat(parent, "creatorOctahedronPowerX", 1);
    this.creatorOctahedronPowerY = XML_getFloat(parent, "creatorOctahedronPowerY", 1);
    this.creatorOctahedronPowerZ = XML_getFloat(parent, "creatorOctahedronPowerZ", 1);
    this.creatorSpherePowerX = XML_getFloat(parent, "creatorSpherePowerX", 2);
    this.creatorSpherePowerY = XML_getFloat(parent, "creatorSpherePowerY", 2);
    this.creatorSpherePowerZ = XML_getFloat(parent, "creatorSpherePowerZ", 2);
    this.creatorCylinderPowerX = XML_getFloat(parent, "creatorCylinderPowerX", 2);
    this.creatorCylinderPowerY = XML_getFloat(parent, "creatorCylinderPowerY", 2);
    this.creatorCylinderPowerZ = XML_getFloat(parent, "creatorCylinderPowerZ", CubePower);
    this.creatorCushionPowerX = XML_getFloat(parent, "creatorCushionPowerX", CubePower);
    this.creatorCushionPowerY = XML_getFloat(parent, "creatorCushionPowerY", CubePower);
    this.creatorCushionPowerZ = XML_getFloat(parent, "creatorCushionPowerZ", 2);

    this.creatorSphereDegree = XML_getInt(parent, "creatorSphereDegree");
    this.creatorCylinderDegree = XML_getInt(parent, "creatorCylinderDegree");
    this.creatorConeDegree = XML_getInt(parent, "creatorConeDegree");
    this.creatorPolygonDegree = XML_getInt(parent, "creatorPolygonDegree");

    this.creatorParametricTypeIndex = XML_getInt(parent, "creatorParametricTypeIndex");
    this.creatorTorusOuterRadius = XML_getFloat(parent, "creatorTorusOuterRadius", 1); // matches this class's own current field-declaration default (see above)
    this.creatorTorusInnerRadius = XML_getFloat(parent, "creatorTorusInnerRadius", 0); // matches this class's own current field-declaration default (see above)
    this.creatorParametricStepsU = XML_getInt(parent, "creatorParametricStepsU", 36); // older save files never had this field - 0 would collapse the whole surface to nothing, not a useful fallback
    this.creatorParametricStepsV = XML_getInt(parent, "creatorParametricStepsV", 36);
    // Older save files never had any of these 12 fields - each default
    // below matches this class's own current field-declaration default
    // (see the declarations above), so a save file missing one of these
    // falls back to the same shape the Create menu would make today.
    this.creatorParaboloidDomeDepthScale = XML_getFloat(parent, "creatorParaboloidDomeDepthScale", 2);
    this.creatorHyperboloidHeightScale = XML_getFloat(parent, "creatorHyperboloidHeightScale", 0.5);
    this.creatorHelicoidTurns = XML_getFloat(parent, "creatorHelicoidTurns", 2);
    this.creatorCatenoidHeightScale = XML_getFloat(parent, "creatorCatenoidHeightScale", 0.5);
    this.creatorTractricoidTMax = XML_getFloat(parent, "creatorTractricoidTMax", 1.9612);
    this.creatorScherkHalfWidth = XML_getFloat(parent, "creatorScherkHalfWidth", 0.38 * PI);
    this.creatorDiniTMax = XML_getFloat(parent, "creatorDiniTMax", 1.9612);
    this.creatorDiniTwistPitch = XML_getFloat(parent, "creatorDiniTwistPitch", 0.2);
    this.creatorSeashellTurns = XML_getFloat(parent, "creatorSeashellTurns", 2.5);
    this.creatorSeashellGrowth = XML_getFloat(parent, "creatorSeashellGrowth", 4);
    this.creatorSeashellHeightScale = XML_getFloat(parent, "creatorSeashellHeightScale", 0.76);
    this.creatorSeashellOuterRadius = XML_getFloat(parent, "creatorSeashellOuterRadius", 1.2);
    this.creatorSeashellInnerRadius = XML_getFloat(parent, "creatorSeashellInnerRadius", 0.72);
    this.creatorDomeFrequency = XML_getFloat(parent, "creatorDomeFrequency", 0.5);
    this.creatorEggCrateAmplitude = XML_getFloat(parent, "creatorEggCrateAmplitude", 0.5);
    this.creatorMonkeySaddleCoefficient = XML_getFloat(parent, "creatorMonkeySaddleCoefficient", 1);
    this.creatorConoidLineY = XML_getFloat(parent, "creatorConoidLineY", -1);
    this.creatorConoidArchY = XML_getFloat(parent, "creatorConoidArchY", 1);
    // Older save files never had any of these 10 fields either - each
    // default below matches this class's own current field-declaration
    // default (see the declarations above), same "falls back to the
    // same shape the Create menu would make today" reasoning as the 12
    // fields above.
    this.creatorTorusKnotP = XML_getFloat(parent, "creatorTorusKnotP", 2);
    this.creatorTorusKnotQ = XML_getFloat(parent, "creatorTorusKnotQ", 3);
    this.creatorTorusKnotOuterRadius = XML_getFloat(parent, "creatorTorusKnotOuterRadius", 0.75);
    this.creatorTorusKnotInnerRadius = XML_getFloat(parent, "creatorTorusKnotInnerRadius", 0.5);
    this.creatorTorusKnotTubeRadius = XML_getFloat(parent, "creatorTorusKnotTubeRadius", 0.25);
    this.creatorSupertoroidOuterRadius = XML_getFloat(parent, "creatorSupertoroidOuterRadius", 1);
    this.creatorSupertoroidInnerRadius = XML_getFloat(parent, "creatorSupertoroidInnerRadius", 0);
    this.creatorSupertoroidTubeRoundness = XML_getFloat(parent, "creatorSupertoroidTubeRoundness", 1);
    this.creatorSupertoroidRingRoundness = XML_getFloat(parent, "creatorSupertoroidRingRoundness", 1);
    this.creatorEnneperExtent = XML_getFloat(parent, "creatorEnneperExtent", 0.735);
    this.creatorPersonTypeIndex = XML_getInt(parent, "creatorPersonTypeIndex");
    this.creatorPlantTypeIndex = XML_getInt(parent, "creatorPlantTypeIndex");

    this.creatorModel1DTypeIndex = XML_getInt(parent, "creatorModel1DTypeIndex");
    this.creatorModel1DDegreeMax = XML_getInt(parent, "creatorModel1DDegreeMax");
    this.creatorModel1DSeed = XML_getInt(parent, "creatorModel1DSeed");
    this.creatorModel1DTrunkSize = XML_getFloat(parent, "creatorModel1DTrunkSize");
    this.creatorModel1DLeafSize = XML_getFloat(parent, "creatorModel1DLeafSize");

    this.creatorMeshOrSolidMode = XML_getInt(parent, "creatorMeshOrSolidMode");
    this.creatorSnapModeIndex = XML_getInt(parent, "creatorSnapModeIndex");

    this.modifierTessellateRows = XML_getInt(parent, "modifierTessellateRows");
    this.modifierTessellateColumns = XML_getInt(parent, "modifierTessellateColumns");
    this.tileEdgeSize = XML_getFloat(parent, "tileEdgeSize", 1.0); // older save files never had this field - 0 would mean every tile collapses to a point, not a useful fallback
    this.tileRotation = XML_getFloat(parent, "tileRotation", 0);
    this.tileStarSpikeAngle = XML_getFloat(parent, "tileStarSpikeAngle", 0); // 0 is the current disabled sentinel, same as the in-code default
    this.modifierOpeningDepth = XML_getFloat(parent, "modifierOpeningDepth");
    this.modifierOpeningArea = XML_getFloat(parent, "modifierOpeningArea");
    this.modifierOpeningDeviation = XML_getFloat(parent, "modifierOpeningDeviation");
    this.modifierPassiveSolarTouchStep = XML_getFloat(parent, "modifierPassiveSolarTouchStep", 0.25); // older save files never had this field - 0 would mean Passive Solar Touch does nothing, not a useful fallback
    this.modifierPassiveSolarTouchAngle = XML_getFloat(parent, "modifierPassiveSolarTouchAngle", 45); // older save files never had this field - 0 would freeze every vertex as an "edge", not a useful fallback
    this.modifierPassiveSolarInsetDepth = XML_getFloat(parent, "modifierPassiveSolarInsetDepth", 0.125); // older save files never had this field - 0 would mean no in-plane shrink at all, not a useful fallback
    this.modifierPassiveSolarInsetStep = XML_getFloat(parent, "modifierPassiveSolarInsetStep", 0.25); // older save files never had this field - 0 would mean Passive Solar Inset never recedes inward, not a useful fallback
    this.modifierWeldThreshold = XML_getFloat(parent, "modifierWeldThreshold");
    this.modifierCorrugateBumpAmount = XML_getFloat(parent, "modifierCorrugateBumpAmount", 0.25); // older save files never had this field
    this.modifierOffsetAmount = XML_getFloat(parent, "modifierOffsetAmount");
    this.modifierInsetDepth = XML_getFloat(parent, "modifierInsetDepth", 0.1); // older save files never had this field - 0 would mean "no inset at all", not a useful fallback
    this.modifierRelaxAmount = XML_getFloat(parent, "modifierRelaxAmount", 0.5); // older save files never had this field - 0 would mean "relax does nothing", not a useful fallback
    this.modifierSkewXY = XML_getFloat(parent, "modifierSkewXY", 0);
    this.modifierSkewXZ = XML_getFloat(parent, "modifierSkewXZ", 0);
    this.modifierSkewYZ = XML_getFloat(parent, "modifierSkewYZ", 0);
    this.modifierTwistX = XML_getFloat(parent, "modifierTwistX", 0);
    this.modifierTwistY = XML_getFloat(parent, "modifierTwistY", 0);
    this.modifierTwistZ = XML_getFloat(parent, "modifierTwistZ", 0);
    this.modifierBendXY = XML_getFloat(parent, "modifierBendXY", 0);
    this.modifierBendXZ = XML_getFloat(parent, "modifierBendXZ", 0);
    this.modifierBendYZ = XML_getFloat(parent, "modifierBendYZ", 0);

    this.exporterScale = XML_getFloat(parent, "exporterScale");
    this.exporterYaxisUp = XML_getInt(parent, "exporterYaxisUp");
    this.exporterPrecisionVertex = XML_getInt(parent, "exporterPrecisionVertex");
    this.exporterPrecisionVertexTexture = XML_getInt(parent, "exporterPrecisionVertexTexture");
    this.exporterMaintainPolygons = XML_getInt(parent, "exporterMaintainPolygons");
    this.exporterMaterialLibrary  = XML_getBoolean(parent, "exporterMaterialLibrary");
    this.exporterDoubleSided = XML_getBoolean(parent, "exporterDoubleSided");
    this.exporterExtraParams = XML_getBoolean(parent, "exporterExtraParams");
    this.exporterColorScaleResolution = XML_getInt(parent, "exporterColorScaleResolution");

    this.currentTool = XML_getInt(parent, "currentTool");
    this.targetAxisIndex = XML_getInt(parent, "targetAxisIndex");
    this.toolParameterModifier = XML_getInt(parent, "toolParameterModifier");
  }


}

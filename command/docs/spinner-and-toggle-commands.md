# Spinner and toggle value commands

Nearly every numeric or on/off spinner in the user interface has a
matching command - 245 of them. They all work the same way:

```
command_name value
```

For example, `day 15` sets the calendar day to 15, and
`climate_typical_year_display_near 1` turns that display option on (`0` turns it off).

A few things worth knowing:

-   **Naming**: a command's name is just its on-screen label, with any
    spaces replaced by underscores - so `Start Hour` becomes `start_hour`,
    but you can also type it with the space instead (`start hour 6`)
    if you find that more readable; both work the same way.
-   **Out-of-range values are rejected**: if a value is outside the
    listed range, the field is left unchanged (nothing happens - no
    error, no value is applied).
-   **Values are rounded**: each field rounds to its own step size, the
    same way dragging the spinner does (e.g. hours round to whole
    numbers, latitude rounds to 0.00001°).
-   Toggle ("on/off") fields accept `0` or `1`.

The tables below are grouped by what they affect, matching the panels in
the user interface.

### Date

| Command | What it sets | Range |
|---|---|---|
| `Day` | Day of the month for the study date | 1 to 31 |
| `Month` | Month for the study date | 1 to 12 |
| `Year` | Year for the study date | 1953 to 2100 |
| `Date` | Study date expressed as days since the March equinox (an alternative to setting day/month/year separately) | 0 to 364 |
| `Begin Day` | Day-of-year offset used internally for solar/shadow calculations - normally kept in sync with Day/Month automatically, but can be nudged independently | 0 to 364 |

### Analysis window

| Command | What it sets | Range |
|---|---|---|
| `Start Hour` | First hour of the day included in the analysis | 0 to 23 |
| `End Hour` | Last hour of the day included in the analysis | 0 to 23 |
| `Days Merged Count` | Number of consecutive days grouped together per analysis step | 1 to 182 |
| `End Day` | Number of days included in the impact plot | 1 to 365 |
| `Day Increment` | Step size (in days) between plotted days | 1.0 to 182.5 |

### Sampling and forecast sources

| Command | What it sets | Range |
|---|---|---|
| `Sample Year Start` | First year of the sampled climate-record range | _(depends on loaded data)_ |
| `Sample Year End` | Last year of the sampled climate-record range | _(depends on loaded data)_ |
| `Sample Member Start` | First ensemble-forecast member included in the sample | _(depends on loaded data)_ |
| `Sample Member End` | Last ensemble-forecast member included in the sample | _(depends on loaded data)_ |
| `Sample Station Start` | First observed-weather station included in the sample | _(depends on loaded data)_ |
| `Sample Station End` | Last observed-weather station included in the sample | _(depends on loaded data)_ |
| `Climate Based Solar Forecast` | 0 = off, 1 = use climate data for the solar forecast | 0 to 1 |
| `Climate Based Weather Forecast` | 0 = linear, 1 = average, 2 = sky-based air-temperature/humidity forecast | 0 to 2 |
| `Temporal Filter Setting` | 0 = hourly, 1 = daily data filtering | 0 to 1 |
| `Ensemble Observation Max Days` | Maximum number of days considered for forecast/observed data | 0 to 31 |
| `Trend periodHours` | Length of the trend period, in hours | 1 to 384 |
| `Weighted equal trend` | -1/0/1 - how samples are weighted when computing the trend | -1 to 1 |

### Location

| Command | What it sets | Range |
|---|---|---|
| `Location Latitude` | Project location's latitude (also updates the selected weather station) | -85 to 85 |
| `Location Longitude` | Project location's longitude (also updates the selected weather station) | -180 to 180 |

### Weather-station display

| Command | What it sets | Range |
|---|---|---|
| `Climate Typical Year Display Near` | Toggle: highlight the nearest EPW/TMY station on the map | 0 or 1 |
| `Climate Engineering Display Near` | Toggle: highlight the nearest Climate Engineering station on the map | 0 or 1 |
| `CLMREC Display Near` | Toggle: highlight the nearest Climate Archive station on the map | 0 or 1 |
| `NAEFS Forecast Display Near` | Toggle: highlight the nearest NAEFS Forecast point on the map | 0 or 1 |
| `SWOB Display Near` | Toggle: highlight the nearest Ensemble Observation station on the map | 0 or 1 |
| `Climate Typical Year Display All` | 0 = hide, 1 = show, 2 = show with labels - all EPW/TMY stations | 0 to 2 |
| `Climate Engineering Display All` | 0 = hide, 1 = show, 2 = show with labels - all Climate Engineering stations | 0 to 2 |
| `CLMREC Display All` | 0 = hide, 1 = show, 2 = show with labels - all Climate Archive stations | 0 to 2 |
| `NAEFS Forecast Display All` | 0 = hide, 1 = show, 2 = show with labels - all NAEFS Forecast points | 0 to 2 |
| `SWOB Display All` | 0 = hide, 1 = show, 2 = show with labels - all Ensemble Observation stations | 0 to 2 |

### Camera

| Command | What it sets | Range |
|---|---|---|
| `Current Camera Index` | Index of the active saved camera/viewport | _(depends on loaded data)_ |
| `Camera Clip Near` | Near clipping distance for the active camera | 0.01 to 100 |
| `Camera Clip Far` | Far clipping distance for the active camera | 1000 to 2000000000 |

### Selection tools (3D-select)

| Command | What it sets | Range |
|---|---|---|
| `Pivot Alignment X` | Selection's X alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Pivot Alignment Y` | Selection's Y alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Pivot Alignment Z` | Selection's Z alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Position Selection` | Move the selection along the current move axis by this offset (relative to its previous value, like dragging the spinner) | -50.0 to 50.0 |
| `Position Vector Index` | Move axis used by 3D-select.position: 0 = X, 1 = Y, 2 = Z, 3 = all | 0 to 3 |
| `Rotation Selection` | Rotate the selection about the current rotate axis by this angle in degrees (relative to its previous value) | -180.0 to 180.0 |
| `Rotation Vector Index` | Rotate axis used by 3D-select.rotation: 0 = X, 1 = Y, 2 = Z | 0 to 2 |
| `Scale Selection` | Scale the selection about the current scale axis (relative to its previous value; each unit change doubles/halves the size) | -8.0 to 8.0 |
| `Scale Vector Index` | Scale axis used by 3D-select.scale: 0 = X, 1 = Y, 2 = Z, 3 = all | 0 to 3 |
| `Soft Selection Falloff Power` | Falloff power of soft (proportional) selection | 0.125 to 8.0 |
| `Soft Selection Falloff Radius` | Radius of influence of soft (proportional) selection | 0.01 to 100 |
| `Pivot Display Reference` | Toggle: show the reference pivot point | 0 or 1 |
| `Group Display Pivot` | Toggle: show the selected group's pivot point | 0 or 1 |
| `Group Display Box` | Toggle: draw the selected group's bounding box | 0 or 1 |
| `Group Display Edges` | Toggle: draw the selected group's edges | 0 or 1 |
| `Face Display Edges` | Toggle: draw edges of selected faces | 0 or 1 |
| `Face Display Vertex Selection` | Toggle: label selected faces with their vertex count | 0 or 1 |
| `Vertex Display Markers` | Toggle: draw selected vertices | 0 or 1 |
| `Polyline Display Vertices` | Toggle: draw vertices of selected polylines | 0 or 1 |
| `Polyline Display Vertex Selection` | Toggle: label selected polylines with their vertex count | 0 or 1 |
| `Solid Display Edges` | Toggle: draw edges of selected solids | 0 or 1 |
| `Section Display Edges` | Toggle: draw edges of selected sections | 0 or 1 |
| `Camera Display Frustum` | Toggle: draw camera outlines for the selection | 0 or 1 |
| `Model1DDisplay Bounds` | Toggle: draw edges of selected 1D models (trees, poles, etc.) | 0 or 1 |
| `Model2DDisplay Bounds` | Toggle: draw edges of selected 2D models | 0 or 1 |
| `Terrain Display Vertices` | Toggle: draw selected land points | 0 or 1 |
| `Create3D Display Edges` | Toggle: draw edges while creating new geometry | 0 or 1 |
| `Create3D Display Vertices` | Toggle: draw vertices while creating new geometry | 0 or 1 |
| `Create3D Display Normals` | Toggle: draw normals while creating new geometry | 0 or 1 |

### New-object defaults (3D-create)

| Command | What it sets | Range |
|---|---|---|
| `Default Layer` | Default layer assigned to new objects | 0 to 16 |
| `Default Material` | Default material index for new objects (-1 = none) | -1 to 8 |
| `Default Visibility` | Default visibility (-1/0/1) assigned to new faces | -1 to 1 |
| `Creator Weight` | Default weight/thickness assigned to new 1D model segments | -20 to 20 |
| `Default Tessellation` | Default tessellation level applied to new faces | 0 to 6 |
| `Create3D Display Tessellation` | Extra subdivision applied to material-0 faces only - see [Object creation](core-commands.md#object-creation) above - for smoother shading/export and more solar sample points per face | 0 to 4 |
| `Creator Snap Mode Index` | Toggle: snap new objects to the land surface/grid while placing them | 0 to 1 |
| `Creator Orientation` | Default orientation angle (degrees) for new objects | 0 to 360 |
| `Creator Volume` | Default target volume for new objects that size themselves by volume | 0 to 1000000000 |
| `Creator Height` | Default height for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Length` | Default length for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Width` | Default width for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Cone Degree` | Default number of sides for new cones | 3 to 36 |
| `Creator Cylinder Degree` | Default number of sides for new cylinders | 3 to 36 |
| `Creator Sphere Degree` | Default subdivision level for new spheres | 0 to 5 |
| `Creator Polygon Degree` | Default number of sides for new polygon-based objects | 3 to 36 |
| `Creator Uniform Superellipsoid Power` | Default exponent applied to all three axes of new superellipsoid-style objects (cushions, superspheres, ...) | _(depends on loaded data)_ |
| `Creator Superellipsoid Power X` | Default X-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Superellipsoid Power Y` | Default Y-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Superellipsoid Power Z` | Default Z-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Model1D Type Index` | Default sub-type for the current creation tool | 0 to 0 |
| `Creator Parametric Type Index` | Default parametric-object variant (1-30, 7 is Torus, 18 is Seashell, 19 is Torus Knot, 20 is Supertoroid, 21 is Enneper Surface, 22 is Double Cone, 23 is Rounded Barrel, 24 is Pinched Hourglass, 25 is Twisted Paraboloid, 26 is Morphing Superellipse Volcano, 27 is Quartic Double Saddle, 28 is Product-Sine Ripple, 29 is Lissajous Pillow, 30 is Four-Spike Crater) used by the Parametric creation tools | 1 to 30 |
| `Creator Parametric Steps U` | Default u-direction grid resolution (segment count), shared across every parametric-object variant | 3 to 120 |
| `Creator Parametric Steps V` | Default v-direction grid resolution (segment count), shared across every parametric-object variant | 3 to 120 |
| `Creator Torus Outer Radius` | Default ring outer (farthest-from-center) radius for new Torus parametric objects - replaces the old minor:major tube ratio | 0.01 to 10 |
| `Creator Torus Inner Radius` | Default ring inner (hole-edge) radius for new Torus parametric objects - 0 is a valid "horn torus" (hole closed to a point) | 0 to 9.9 |
| `Creator Paraboloid Dome Depth Scale` | Default apex-to-rim depth scale for new Paraboloid Dome parametric objects | 0.1 to 10 |
| `Creator Hyperboloid Height Scale` | Default height scale for new Hyperboloid of Revolution parametric objects | 0.1 to 10 |
| `Creator Helicoid Turns` | Default number of full turns for new Helicoid parametric objects | 0.5 to 10 |
| `Creator Catenoid Height Scale` | Default height scale for new Catenoid parametric objects (independent of Creator Hyperboloid Height Scale) | 0.1 to 10 |
| `Creator Tractricoid T Max` | Default t-max for new Tractricoid parametric objects | 0.1 to 10 |
| `Creator Scherk Half Width` | Default domain half-width for new Scherk's Surface parametric objects | 0.05 to 1.5 |
| `Creator Dini T Max` | Default t-max for new Dini's Surface parametric objects (independent of Creator Tractricoid T Max) | 0.1 to 10 |
| `Creator Dini Twist Pitch` | Default twist pitch for new Dini's Surface parametric objects | 0 to 2 |
| `Creator Seashell Turns` | Default spiral turn count for new Seashell parametric objects | 0.5 to 10 |
| `Creator Seashell Growth` | Default log-spiral growth curvature for new Seashell parametric objects - no longer tied to final size (see the outer/inner radius pair below), purely how convex the ramp from the pointed apex up to the full-size opening is | 1.01 to 10 |
| `Creator Seashell Height Scale` | Default height scale for new Seashell parametric objects, scaled by the same 0 (apex) .. 1 (opening) ramp as the radii below | 0 to 3 |
| `Creator Seashell Outer Radius` | Default ring outer (farthest-from-center) radius at the spiral's own outermost coil (the opening) for new Seashell parametric objects - ramps down to 0 at the apex; replaces the old tube:centerline ratio | 0.01 to 10 |
| `Creator Seashell Inner Radius` | Default ring inner (hole-edge) radius at the outermost coil for new Seashell parametric objects - ramps down to 0 at the apex together with Creator Seashell Outer Radius | 0 to 9.9 |
| `Creator Dome Frequency` | Default cosine frequency for new Dome Surface parametric objects | 0.1 to 5 |
| `Creator Egg Crate Amplitude` | Default bump/dip height amplitude for new Egg-Crate Surface parametric objects | 0 to 5 |
| `Creator Monkey Saddle Coefficient` | Default u\*v^2 term coefficient for new Monkey Saddle parametric objects | 0 to 10 |
| `Creator Conoid Line Y` | Default straight rail y-position for new Conoid parametric objects (independent of Creator Conoid Arch Y) | -10 to 10 |
| `Creator Conoid Arch Y` | Default vertical arch y-position for new Conoid parametric objects (independent of Creator Conoid Line Y) | -10 to 10 |
| `Creator Torus Knot P` | Default main-axis (toroidal) winding count for new Torus Knot parametric objects - (p, q)=(2, 3) is the classic trefoil knot | 1 to 12 |
| `Creator Torus Knot Q` | Default hole (poloidal) winding count for new Torus Knot parametric objects | 1 to 12 |
| `Creator Torus Knot Outer Radius` | Default centerline-path outer (farthest-from-center) radius for new Torus Knot parametric objects - same role as Creator Torus Outer Radius, applied to the knot's own path rather than the rendered tube | 0.01 to 10 |
| `Creator Torus Knot Inner Radius` | Default centerline-path inner (closest-to-center) radius for new Torus Knot parametric objects | 0 to 9.9 |
| `Creator Torus Knot Tube Radius` | Default solid strand thickness for new Torus Knot parametric objects, independent of the path's own outer/inner radius pair | 0.01 to 5 |
| `Creator Supertoroid Outer Radius` | Default ring outer (farthest-from-center) radius for new Supertoroid parametric objects - same role as Creator Torus Outer Radius | 0.01 to 10 |
| `Creator Supertoroid Inner Radius` | Default ring inner (hole-edge) radius for new Supertoroid parametric objects - same role as Creator Torus Inner Radius | 0 to 9.9 |
| `Creator Supertoroid Tube Roundness` | Default superellipse roundness exponent for the tube (minor) cross-section of new Supertoroid parametric objects - 1 is a plain circle (ordinary Torus), below 1 squares the tube off, above 1 pinches it toward a 4-pointed star | 0.05 to 10 |
| `Creator Supertoroid Ring Roundness` | Default superellipse roundness exponent for the ring (major) footprint of new Supertoroid parametric objects, independent of Creator Supertoroid Tube Roundness | 0.05 to 10 |
| `Creator Enneper Extent` | Default parameter-domain extent for new Enneper Surface parametric objects - how far the classic unbounded Enneper-Weierstrass parameters run before folding into the surface's own self-intersecting ruffles | 0.01 to 5 |
| `Creator Person Type Index` | Default person model variant used when adding people | _(depends on loaded data)_ |
| `Creator Plant Type Index` | Default tree/plant model variant used when adding 1D-trees | _(depends on loaded data)_ |
| `Creator Model1D Seed` | Default random seed for new fractal trees/materials (-1 = random each time) | -1 to 32767 |
| `Creator Model1D Branch Ratio` | Default branch-length ratio for new fractal trees | 0.05 to 1 |
| `Creator Model1D Branch Tilt` | Default branch tilt angle (degrees) for new fractal trees | 0 to 360 |
| `Creator Model1D Branch Twist` | Default branch twist angle (degrees) for new fractal trees | 0 to 360 |
| `Creator Model1D Degree Max` | Default maximum branching degree for new fractal trees | 0 to 12 |
| `Creator Model1D Leaf Size` | Default leaf size for new fractal trees | 0 to 1 |
| `Creator Model1D Tree Base` | Default trunk base radius for new fractal trees | 0 to 4 |
| `Creator Model1D Trunk Size` | Default trunk size for new fractal trees | 0 to 10 |
| `Creator Closed` | Default open/closed state (0/1) for new extruded/mesh geometry | 0 to 1 |

### Modify tools (3D-modify)

| Command | What it sets | Range |
|---|---|---|
| `Modifier Offset Amount` | Distance used by the vertex-offset tools (above/below/expand/shrink) | 0 to 25 |
| `Modifier Opening Area` | Target area for newly inserted openings (windows/doors) | 0 to 1 |
| `Modifier Opening Depth` | Depth (inset/outset) of newly inserted openings | -10 to 10 |
| `Modifier Opening Deviation` | Allowed random deviation applied to inserted openings | 0 to 1 |
| `Modifier Tessellate Rows` | Number of rows used by the row/column tessellation tool | 1 to 100 |
| `Modifier Tessellate Columns` | Number of columns used by the row/column tessellation tool | 1 to 100 |
| `Modifier Corrugate Bump Amount` | How far `Corrugate Selected Faces` bumps each non-hub vertex out along its own averaged normal, as a fraction of that vertex's own local quad size (not a world-unit offset, so it stays sane at any model scale) | -2 to 2 |
| `Tile Edge Size` | Shared edge length used by the Square/Hexagon/Equilateral Tiling tools | 0.01 to 25 |
| `Tile Rotation` | Rotation (degrees), on top of the default alignment to the face's own first edge, used by every Tiling tool | -360 to 360 |
| `Tile Star Spike Angle` | Shape-relative star-notch angle (degrees above each tile shape's own self-intersection floor) used by every Tiling tool; 0 (the default) disables the star transform, a positive value stars each tile with spikes at its own corners and notches pulled in near each edge's midpoint, a negative value flips that - spikes at each edge's own midpoint, notches pulled in at the tile's own corners - with the same magnitude giving the same sharpness either way | -170 to 170 |
| `Modifier Weld Threshold` | Maximum distance between vertices for the weld tools to merge them | 0 to 10 |
| `Modifier Relax Amount` | How strongly `Relax Selected Vertices` pulls each vertex toward its neighbors' average position (0 = no change, 1 = fully snaps) | 0 to 1 |
| `Modifier Skew XY` | Shear factor for `Skew Selected Vertices`: offsets X per 1m of Y from the selection's bounding-box center | -5 to 5 |
| `Modifier Skew XZ` | Shear factor for `Skew Selected Vertices`: offsets X per 1m of Z from the selection's bounding-box center | -5 to 5 |
| `Modifier Skew YZ` | Shear factor for `Skew Selected Vertices`: offsets Y per 1m of Z from the selection's bounding-box center | -5 to 5 |
| `Modifier Twist X` | Rotation (degrees) around X per 1m of X offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Twist Y` | Rotation (degrees) around Y per 1m of Y offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Twist Z` | Rotation (degrees) around Z per 1m of Z offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Bend XY` | Circular-arc bend (degrees per meter) in X driven by Y offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Bend XZ` | Circular-arc bend (degrees per meter) in X driven by Z offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Bend YZ` | Circular-arc bend (degrees per meter) in Y driven by Z offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Passive Solar Touch Step` | Distance (meters) a harmful vertex is pulled in, opposite its own averaged face normal, per run of `Passive Solar Touch Selected Vertices` | 0 to 2 |
| `Modifier Passive Solar Touch Angle` | A vertex whose surrounding faces' normals diverge by more than this (not coplanar enough) is treated as an edge/corner and left untouched by `Passive Solar Touch Selected Vertices` | 0 to 90 |
| `Modifier Passive Solar Inset Depth` | In-plane distance (meters) `Passive Solar Inset` shrinks a harmful face inward from every edge - its own value, separate from `Modifier Inset Depth` | 0 to 25 |
| `Modifier Passive Solar Inset Step` | Distance (meters) `Passive Solar Inset` additionally recedes the new inner face, opposite the face's own normal, into the solid | 0 to 2 |

### Export defaults (3D-export)

| Command | What it sets | Range |
|---|---|---|
| `Exporter Scale` | Uniform scale factor applied to exported geometry | .001 to 1000 |
| `Exporter Double Sided` | Toggle: include back-facing faces when exporting | 0 or 1 |
| `Exporter Yaxis Up` | Toggle: swap the Z and Y axes on export (for tools that use Y-up) | 0 to 1 |
| `Exporter Maintain Polygons` | Toggle: export polylines as connected poly-to-poly geometry | 0 to 1 |
| `Exporter Material Library` | Toggle: write a companion material-library file on export | 0 or 1 |
| `Exporter ColorScale Resolution` | Number of colour steps used when exporting palette-based (impact/solar) shading | 32 to 2048 |
| `Exporter Precision Vertex` | Number of decimal places kept for exported vertex coordinates | 0 to 6 |
| `Exporter Precision Vertex Texture` | Number of decimal places kept for exported texture coordinates | 0 to 6 |

### Land

| Command | What it sets | Range |
|---|---|---|
| `Terrain Display Surface` | Toggle: show the land surface | 0 or 1 |
| `Terrain Display Texture` | Toggle: show the land texture (aerial imagery) | 0 or 1 |
| `Terrain Display Points` | Toggle: show land survey points | 0 or 1 |
| `Terrain Display Depth` | Toggle: shade the land by elevation/depth | 0 or 1 |
| `Terrain Display Tessellation` | Tessellation-display mode for the land surface | 0 to 4 |
| `Terrain Load Mesh` | Toggle: (re)load the land mesh from its topography source | 0 or 1 |
| `Terrain Load Textures` | Toggle: (re)load the land texture images | 0 or 1 |
| `Terrain Skip Start` | First row/column of the land grid to skip (for coarser previews) | _(depends on loaded data)_ |
| `Terrain Skip End` | Last row/column of the land grid to skip | _(depends on loaded data)_ |
| `Terrain ColorScale Index` | Colour-scale index used for land elevation shading | _(depends on loaded data)_ |
| `Terrain ColorScale Direction` | Colour-scale direction (-2..2) for land elevation shading | -2 to 2 |
| `Terrain ColorScale Factor` | Colour-scale multiplier for land elevation shading | 0.001 to 0.5 |
| `Faces Area ColorScale Index` | Colour-scale index for face-area shading | _(depends on loaded data)_ |
| `Faces Area ColorScale Direction` | Colour-scale direction for face-area shading | -2 to 2 |
| `Faces Area ColorScale Factor` | Colour-scale multiplier for face-area shading | 0.0001 to 64 |
| `Faces Phase Ratio ColorScale Index` | Colour-scale index for face-phase-ratio shading | _(depends on loaded data)_ |
| `Faces Phase Ratio ColorScale Direction` | Colour-scale direction for face-phase-ratio shading | -2 to 2 |
| `Faces Phase Ratio ColorScale Factor` | Colour-scale multiplier for face-phase-ratio shading | 0.01 to 16 |

### Sky, sun, moon and atmosphere

| Command | What it sets | Range |
|---|---|---|
| `Sky Scenario Setting` | 1-4: sky rendering mode (clear/overcast/etc.) | 1 to 4 |
| `Sky3D Radius` | Radius of the sky dome | 1 to 4000000 |
| `Sky3D Display Tessellation` | Tessellation-display mode for the sky dome | 0 to 4 |
| `Sky3D Display Surface` | Toggle: show the sky dome surface | 0 or 1 |
| `Sun3D Display Surface` | Toggle: show the sun disc | 0 or 1 |
| `Sun3D Display Texture` | Toggle: show the sun texture | 0 or 1 |
| `Sun3D Display Path` | Toggle: show the sun's daily path | 0 or 1 |
| `Sun3D Display Pattern` | Toggle: show the sun's annual pattern (analemma) | 0 or 1 |
| `Sun3D fitInSkyDome` | Toggle: scale the sun path/pattern to fit inside the sky dome | 0 or 1 |
| `Moon3D Display Surface` | Toggle: show the moon | 0 or 1 |
| `Moon3D Display Texture` | Toggle: show the moon texture | 0 or 1 |
| `Moon3D fitInSkyDome` | Toggle: scale the moon to fit inside the sky dome | 0 or 1 |
| `Tropo3D Display Surface` | Toggle: show the troposphere layer | 0 or 1 |
| `Tropo3D Display Texture` | Toggle: show the troposphere texture | 0 or 1 |
| `Earth3D Display Surface` | Toggle: show the Earth globe surface | 0 or 1 |
| `Earth3D Display Texture` | Toggle: show the Earth globe texture | 0 or 1 |
| `Earth3D Level Of Detail` | Level of detail (tile resolution) used for the Earth globe texture | 0.0625 to 16 |
| `Celestial Magnification` | Visual size multiplier for the sun/moon/planets | 1 to 64 |

The Moon's simulated position (and phase) is anchored to a real,
documented New Moon (2000-01-06, 18:13:42 UTC) so it now tracks where
the real Moon actually is, rather than drifting by an arbitrary offset
as it previously did. This is still a simplified model, not a precise
ephemeris, so small (roughly degree-scale) differences from a full
astronomical calculation remain expected.

### Shading colour palettes

| Command | What it sets | Range |
|---|---|---|
| `Study Active ColorScale Index` | Colour-scale index for active-surface impact shading | _(depends on loaded data)_ |
| `Study Active ColorScale Direction` | Colour-scale direction for active-surface impact shading | -2 to 2 |
| `Study Active ColorScale Factor` | Colour-scale multiplier for active-surface impact shading | 0.125 to 8 |
| `Study Passive ColorScale Index` | Colour-scale index for passive-surface impact shading | _(depends on loaded data)_ |
| `Study Passive ColorScale Direction` | Colour-scale direction for passive-surface impact shading | -2 to 2 |
| `Study Passive ColorScale Factor` | Colour-scale multiplier for passive-surface impact shading | 0.125 to 8 |
| `Statistical Ranges ColorScale Index` | Colour-scale index for sorted-value shading | _(depends on loaded data)_ |
| `Statistical Ranges ColorScale Direction` | Colour-scale direction for sorted-value shading | -2 to 2 |
| `Statistical Ranges ColorScale Factor` | Colour-scale multiplier for sorted-value shading | 0.125 to 8 |
| `Probabilities ColorScale Index` | Colour-scale index for probability shading | _(depends on loaded data)_ |
| `Probabilities ColorScale Direction` | Colour-scale direction for probability shading | -2 to 2 |
| `Probabilities ColorScale Factor` | Colour-scale multiplier for probability shading | 0.125 to 8 |
| `Faces Active ColorScale Index` | Colour-scale index for face shading, active side | _(depends on loaded data)_ |
| `Faces Active ColorScale Direction` | Colour-scale direction for face shading, active side | -2 to 2 |
| `Faces Active ColorScale Factor` | Colour-scale multiplier for face shading, active side | 0.125 to 8 |
| `Faces Passive ColorScale Index` | Colour-scale index for face shading, passive side | _(depends on loaded data)_ |
| `Faces Passive ColorScale Direction` | Colour-scale direction for face shading, passive side | -2 to 2 |
| `Faces Passive ColorScale Factor` | Colour-scale multiplier for face shading, passive side | 0.125 to 8 |
| `Solids ColorScale Index` | Colour-scale index for solid shading | _(depends on loaded data)_ |
| `Solids ColorScale Direction` | Colour-scale direction for solid shading | -2 to 2 |
| `Solids ColorScale Factor` | Colour-scale multiplier for solid shading | 0.0001 to 64 |
| `Sky3D Active ColorScale Index` | Colour-scale index for the sky dome, active-side shading | _(depends on loaded data)_ |
| `Sky3D Active ColorScale Direction` | Colour-scale direction for the sky dome, active-side shading | -2 to 2 |
| `Sky3D Active ColorScale Factor` | Colour-scale multiplier for the sky dome, active-side shading | 0.125 to 8 |
| `Sky3D Passive ColorScale Index` | Colour-scale index for the sky dome, passive-side shading | _(depends on loaded data)_ |
| `Sky3D Passive ColorScale Direction` | Colour-scale direction for the sky dome, passive-side shading | -2 to 2 |
| `Sky3D Passive ColorScale Factor` | Colour-scale multiplier for the sky dome, passive-side shading | 0.125 to 8 |
| `Sun3D Active ColorScale Index` | Colour-scale index for the sun path, active-side shading | _(depends on loaded data)_ |
| `Sun3D Active ColorScale Direction` | Colour-scale direction for the sun path, active-side shading | -2 to 2 |
| `Sun3D Active ColorScale Factor` | Colour-scale multiplier for the sun path, active-side shading | 0.125 to 8 |
| `Sun3D Passive ColorScale Index` | Colour-scale index for the sun path, passive-side shading | _(depends on loaded data)_ |
| `Sun3D Passive ColorScale Direction` | Colour-scale direction for the sun path, passive-side shading | -2 to 2 |
| `Sun3D Passive ColorScale Factor` | Colour-scale multiplier for the sun path, passive-side shading | 0.125 to 8 |
| `WindFlows ColorScale Index` | Colour-scale index for wind-flow shading | _(depends on loaded data)_ |
| `WindFlows ColorScale Direction` | Colour-scale direction for wind-flow shading | -2 to 2 |
| `WindFlows ColorScale Factor` | Colour-scale multiplier for wind-flow shading | 0.01 to 1.0 |

### Solid and solar impact analysis

| Command | What it sets | Range |
|---|---|---|
| `Current Data Source` | Which loaded data source the impact analysis is computed from | _(depends on loaded data)_ |
| `Impact Layer Index` | Which impact statistic is shown: minimum, median, or maximum | 0 to 8 |
| `Impact Display Day` | Which day (within the plotted range) is currently shown | _(depends on loaded data)_ |
| `SolidImpacts sectionType` | Whether a solid-impact analysis section is active | 0 to 1 |
| `SolarImpacts sectionType` | Whether a solar-impact analysis section is active | 0 to 1 |
| `Solid Impacts Grade` | Ground slope/grade used for solid-impact analysis | 0.0001 to 64.0 |
| `Solid Impacts Power` | Exponent applied when weighting solid-impact results | 0.0001 to 64.0 |
| `Solid Impacts Process Sub Divisions` | Number of subdivisions used when processing solid impacts | 0 to 3 |
| `Solid Impacts Position Step` | Step size used when stepping through impact-analysis positions | 5 to 80 |
| `Solid Impacts RotX` | Rotation of the current impact-analysis section | -360 to 360 |
| `Solid Impacts SizeX` | Width (along local X) of the current impact-analysis section | 0.125 to 3200 |
| `Solid Impacts SizeY` | Height (along local Y) of the current impact-analysis section | 0.125 to 3200 |
| `Solid Impacts X` | X offset of the current impact-analysis section | -10000 to 10000 |
| `Solid Impacts Y` | Y offset of the current impact-analysis section | -10000 to 10000 |
| `Solid Impacts Z` | Z offset (elevation) of the current impact-analysis section | -1000 to 1000 |
| `Solid Impacts Wind Speed` | Wind speed (m/s) used for wind-impact analysis | 1 to 16 |
| `Solid Impacts Wind Direction` | Wind direction (degrees) used for wind-impact analysis | 0 to 360 |
| `SolidImpacts Display Points` | Toggle: show solid-impact analysis points | 0 or 1 |
| `Solid Impacts Display Lines` | Toggle: show solid-impact analysis lines | 0 or 1 |
| `SolidImpacts Display Image` | Toggle: show the rendered solid-impact image | 0 or 1 |
| `SolarImpacts Display Image` | Toggle: show the rendered solar-impact image | 0 or 1 |
| `Probability Width Interval` | Bucket size (hours) used when computing probability distributions | 1 to 24 |
| `Probability Height Interval` | Number of buckets used when computing probability distributions | 2 to 32 |
| `Show Raw Lines` | Toggle: include raw data in the plotted graph | 0 or 1 |
| `Show Probabilities` | Toggle: include probability curves in the plotted graph | 0 or 1 |
| `Show Statistical Ranges` | Toggle: include the sorted-value curve in the plotted graph | 0 or 1 |
| `Show Statistics` | Toggle: include summary statistics in the plotted graph | 0 or 1 |
| `Raw Lines Exporter` | Toggle: also export the raw data as an ASCII text file | 0 or 1 |
| `Probabilities Exporter` | Toggle: also export the probability data as an ASCII text file | 0 or 1 |
| `Normal Lines Exporter` | Toggle: also export the summary statistics as an ASCII text file | 0 or 1 |
| `Record Solar Analysis in JPG` | Toggle: save each solar-analysis frame as a JPG | 0 to 1 |
| `Record Solid Impact in JPG` | Toggle: save each solid-impact frame as a JPG | 0 to 1 |
| `Record Solid Impact In PDF` | Toggle: save each solid-impact frame as a PDF | 0 to 1 |
| `Plot Layout Index` | Layout preset used for the multi-panel diagram view (-3: project schedule/Gantt plot; -2/-1: YC-book-style annual cycle diagram; 0-8: weather/impact layouts) | -3 to 8 |
| `Sonification Hour Interval` | Spacing (hours) between the columns the sonification piano-roll (Layout 9) and MIDI/MusicXML export sweep - 1 sonifies every hour, 4 (the default) every fourth hour, etc. Skipped hours are left out of the sequence entirely rather than played as a silent gap | 1 to 4 |

### Wind roses and wind flow

| Command | What it sets | Range |
|---|---|---|
| `WindRoses Display Image` | Toggle: show the rendered wind-rose image | 0 or 1 |
| `Wind Roses Plane Size` | Display scale of the wind-rose diagram | 50 to 3200 |
| `Wind Roses Image Resolution` | Pixel resolution used when rendering the wind-rose image | 200 to 600 |
| `Opacity Percentage` | Opacity scale used when drawing the wind-rose diagram | 1 to 100 |
| `WindFlows Display All` | Toggle: show all wind-flow lines | 0 or 1 |

### Other Display  toggles

| Command | What it sets | Range |
|---|---|---|
| `Faces Display All` | Toggle: show all faces | 0 or 1 |
| `Solids Display All` | Toggle: show all solids | 0 or 1 |
| `Model1Ds Display All` | Toggle: show all 1D models (trees, poles, etc.) | 0 or 1 |
| `Model1Ds Display Leaves` | Toggle: show leaves on 1D tree models | 0 or 1 |
| `Model2Ds Display All` | Toggle: show all 2D models | 0 or 1 |
| `Polylines Display All` | Toggle: show all polylines | 0 or 1 |
| `Sections Display All` | Toggle: show all sections | 0 or 1 |
| `Cameras Display All` | Toggle: show all saved cameras | 0 or 1 |

### Miscellaneous

| Command | What it sets | Range |
|---|---|---|
| `World Scale` | Overall display scale applied to placed objects | 0.0000001 to 1000000 |
| `Face To Section Lift` | How far a face-converted section is lifted off its source face's plane | 0 to 10 |
| `Interpolation Weight` | Weight applied when interpolating between data points | 0 to 5 |
| `Develop Layer Angle Inclination` | Inclination angle (degrees) used for solid-impact analysis | 0 to 90 |
| `Develop Layer Angle Orientation` | Orientation angle (degrees) used for solid-impact analysis | 0 to 360 |
| `Vertical Unit Scale` | Selected solid's impact-analysis scale factor | 0.0001 to 10000 |
| `Add To Last Group` | Toggle: add newly created objects to the most recently used group | 0 or 1 |

### Developer/debug

| Command | What it sets | Range |
|---|---|---|
| `Develop Layer Option` | (developer/debug option) | 0 to 11 |
| `Develop Layer Interval` | (developer/debug option) | 0 to 3 |

------------------------------------------------------------------------


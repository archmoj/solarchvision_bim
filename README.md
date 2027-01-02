# SOLARCHVISION-BIM

**Bring space, time, energy, and climate into the design process.**

SOLARCHVISION-BIM is an open-source desktop application for **3D modeling, BIM and geographic data integration, and solar-climatic analysis**. It brings building and site geometry together with geographic context, weather and climate data, and time-dependent visualization to help explore how the sun, local climate, weather, and design choices interact.

The SOLARCHVISION approach treats solar exposure and shade as context-dependent effects: they can be beneficial in one season or location and undesirable in another. Use the application to investigate design alternatives across buildings, façades, streets, courtyards, landscapes, neighborhoods, and solar-energy applications.

By combining spatial models with time-varying environmental data, SOLARCHVISION-BIM helps design teams consider energy demand and production, daylight, comfort, health, and safety earlier in the design process.

- **For:** Architects, urban and landscape planners, renewable-energy specialists, researchers, educators, and project teams.
- **Platforms:** GNU/Linux, macOS, and Microsoft Windows.
- **License:** GNU General Public License v2 (GPL-2.0).
- **Repository:** [archmoj/solarchvision_bim](https://github.com/archmoj/solarchvision_bim)
- **Documentation:** [Command reference](command/README.md) · [Import tools](import/README.md) · [Scheduling](schedule/README.md)

> **Scope and limitations:** SOLARCHVISION-BIM supports design exploration and environmental analysis. Results depend on the model, location, input data, processing assumptions, and selected workflow. Outputs are not certified engineering calculations and do not replace professional review or specialist simulations where required.

## Contents

- [Why SOLARCHVISION-BIM?](#why-solarchvision-bim)
- [Get started](#get-started)
- [What can you explore?](#what-can-you-explore)
- [Model interoperability and imports](#model-interoperability-and-imports)
- [3D modeling, editing, and visualization](#3d-modeling-editing-and-visualization)
  - [Sections: the shape-exact cutting plane](#sections-the-shape-exact-cutting-plane)
  - [Render viewport: pixel-exact camera rendering](#render-viewport-pixel-exact-camera-rendering)
- [Design, construction, and operation](#design-construction-and-operation)
- [Geographic context and site modeling](#geographic-context-and-site-modeling)
- [Weather, climate, and geographic data](#weather-climate-and-geographic-data)
- [Modeling and analysis workflow](#modeling-and-analysis-workflow)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Command bar, scripting, and exports](#command-bar-scripting-and-exports)
- [Settings rollout panel](#settings-rollout-panel)
- [Menu bar](#menu-bar)
- [The SOLARCHVISION approach](#the-solarchvision-approach)
- [Statistical scenarios, built from real data](#statistical-scenarios-built-from-real-data)
- [Method and publications](#method-and-publications)
- [Related projects](#related-projects)
- [Technical overview](#technical-overview)
- [Built with the same care throughout](#built-with-the-same-care-throughout)
- [Contribute and follow the project](#contribute-and-follow-the-project)
- [License](#license)

## Why SOLARCHVISION-BIM?

Many design questions are spatial and time-dependent: When does a façade receive useful solar radiation? When does the same exposure contribute to overheating? How do neighboring buildings and trees change shade in a public space? How might these effects vary across seasons, years, or forecast scenarios?

The SOLARCHVISION approach encourages **integrated design** through early, continuous environmental analysis. Evaluating orientation, dimensions, layout, and form while design options are still flexible can reveal opportunities that may be harder to address later. Climate-aware design does not automatically mean higher construction costs: some improvements can come from adjusting core design parameters, although project costs and feasibility must be assessed individually.

The goal is not simply to maximize sunlight or minimize shade. It is to understand how design choices influence the natural and built environment across **space, time, and energy**, and to identify trade-offs before decisions are fixed.

SOLARCHVISION-BIM brings several parts of that investigation into one workspace:

- **Bring models together:** Import supported BIM, CAD, mesh, and point-cloud formats to use existing project geometry as a starting point.
- **Model the place:** Create and edit 3D buildings, surfaces, terrain, trees, and other site elements.
- **Work iteratively:** Use selection and editing tools, with separate undo/redo histories for the 3D scene, 3D viewport, geographic station selection, and 2D study graph.
- **Render efficiently:** Use dedicated one-click SOLARCHVISION render actions to run the required pre-bake and post-processing workflow for the current viewport or all sections.
- **Compare shading consistently:** Use calibrated global, vertex-level, pixel-level camera-render, and section-based shading workflows.
- **Explore solar exposure:** Investigate sun position, solar radiation, shading, and the effects of surrounding geometry.
- **Consider benefits and risks:** Explore when solar exposure may be useful and when shade, overheating, or seasonal environmental conditions may create design concerns.
- **Connect design to location:** Use geographic views, map imagery, station locations, terrain context, and available building and tree data.
- **Explore time and variability:** Compare hours, days, years, and supported forecast scenarios; inspect statistical summaries and percentiles where available.
- **Plan the build, not just the design:** Derive a schedule directly from the geometry itself, check 4D spatio-temporal clashes between scheduled work and nearby structures, and build climate resilience and adaptation into the plan by letting real climate and forecast data shape working seasons and tide-driven blackouts.
- **Support design-team discussions:** Use 3D views, graphs, and supported exports to communicate how proposed changes may affect buildings and outdoor spaces.
- **Build repeatable workflows:** Use the graphical interface, command bar, scripts, and supported export formats.
- **Use and extend open-source software:** Inspect the code, report issues, and adapt the application to your needs.

The analyses available depend on the selected study, model setup, location, and dataset.

## Get started

### 1. Get the application

1. Open the [SOLARCHVISION-BIM GitHub repository](https://github.com/archmoj/solarchvision_bim).
2. Download the repository as a ZIP file or clone it with Git.
3. Open the `dist` directory.
4. Run the executable intended for your operating system, following any release-specific instructions.

Clone the repository with HTTPS:

```sh
git clone https://github.com/archmoj/solarchvision_bim.git
```

For a smaller, shallow clone:

```sh
git clone https://github.com/archmoj/solarchvision_bim.git --depth 1
```

Or use SSH if you have an SSH key configured with GitHub:

```sh
git clone git@github.com:archmoj/solarchvision_bim.git
```

Pre-built files and launch requirements can vary by release. If the application does not start, check the [`dist/` launch instructions](dist/LAUNCH.md) for your platform.

Prefer to run it from source, or contribute code? See [CONTRIBUTING.md](CONTRIBUTING.md) for installing Processing and building/running the sketch directly.

### 2. Try a first study

Start with one clear question—for example, how shade on a building or outdoor space changes throughout the day.

1. **Choose a location.** Use the `Location` menu to set the project location.
2. **Load suitable data.** Load an available weather or climate dataset for the location.
3. **Create or import a scene.** Use `3D-create` to add geometry, or import a supported model or point cloud.
4. **Choose a study.** Open the `Analysis` menu and select an available solar or environmental study.
5. **Inspect the result.** Use the 3D view and available study graphs.
6. **Move through time.** Use the Case Bar to select hours, days, years, or forecast scenarios supported by the dataset.
7. **Save or export.** Save the project or use an available export workflow.

For model-based studies such as `Skin Potential (Active)` and `Skin Potential (Passive)`, use the dedicated **SOLARCHVISION current viewport** or **SOLARCHVISION all sections** render action to run the relevant pre-bake and post-processing steps together. The first action processes the current camera/viewport; the second applies the workflow across the model's sections. These one-click actions reduce the need to invoke the individual preparation and processing steps manually.

### 3. Get familiar with the workspace

- **3D view:** Create, select, edit, and inspect buildings, surfaces, terrain, trees, and other objects. Supported environmental effects are visualized here.
- **World view:** Explore geographic context and work with available map, station, and terrain information. Hover over the map to see which stations are nearby; right-click sets the project location; left-click pins that station list in place (see [Explore the map interactively](#explore-the-map-interactively)).
- **Study/time view:** Inspect time-series graphs, environmental studies, and statistical or scenario results.
- **Case Bar:** Choose the hours, days, and scenarios or years included in a study, and select a statistical summary where available.
- **Command bar:** Enter commands for precise settings and repeatable workflows. Press `TAB` to show or hide it.

The initial layout can vary. Use the `Setup` menu to switch among available 3D models and time-view layouts.

## What can you explore?

### Architecture and building design

- Compare building form, orientation, surface exposure, and shading.
- Investigate how surrounding geometry affects solar access.
- Explore changes in solar exposure across hours, seasons, and supported weather scenarios.
- Consider trade-offs between useful solar gains and unwanted exposure.
- Import existing BIM or CAD geometry and use it as a basis for environmental design studies.

<p align="center">
  <img src="test/image/baseline/skin-active.png" width="700" alt="A stepped building with trees and figures, pixel-exact shaded by Active Potential in kW per square meter, with a month-by-month thumbnail strip and the matching Skin Potential graph below it">
</p>

<p align="center"><sub>A building's own skin, shaded pixel-by-pixel by Active Potential across the year (<code>command/test/skin.svs</code>).</sub></p>

### Urban planning and public space

- Examine relationships among building massing, open space, and surrounding context.
- Explore solar access, shadow patterns, and other microclimate effects in streets, courtyards, parks, and other public spaces.
- Investigate the influence of neighboring buildings, trees, and shading structures.
- Use geographic and weather context to inform early-stage comparisons.
- Build contextual massing from available OpenStreetMap or Overture Maps data using the supplied import scripts.

### Landscape architecture

- Represent terrain, trees, and site elements in a 3D scene.
- Explore how vegetation and structures affect shade and solar exposure.
- Compare landscape alternatives across seasons.
- Use point-cloud data as a basis for site and terrain representation where appropriate.

### Climate and environmental studies

- Work with supported weather, climate, observation, and ensemble forecast datasets.
- Compare selected hours, days, years, and forecast scenarios.
- Inspect statistical summaries such as minimum, average, maximum, and percentiles where supported.
- Study microclimate effects such as wind-flow patterns and solid-impact shading among nearby structures.
- Visualize selected environmental fields and export geometry or model states for other workflows.

<p align="center">
  <img src="test/image/baseline/solid-impacts.png" width="700" alt="Three geodesic domes on a wind-flow-streaked site, with sun and earth markers overhead and a solid-impact-shaded ring around each dome where it blocks the others">
</p>

<p align="center"><sub>Wind-flow streamlines and solid-impact shading computed across three nearby structures (<code>command/test/solids.svs</code>).</sub></p>

### Construction planning and scheduling

- Derive Activity durations directly from the real-world area or length of selected Faces or Polylines, so the schedule moves when the design does.
- Generate working/non-working calendar seasons from real long-term climate data, and sharpen near-term dates with live ensemble forecasts as they arrive.
- Block a coastal schedule around spring tides, computed from the same lunar-phase model driving the Moon's own position in the sky.
- Flag 4D spatio-temporal clashes—geometry close in space *and* overlapping in scheduled time—and review Critical, Delayed, Completed, Not Started, In Progress, or On Hold status at a glance.
- Link 3D model geometry to Activities and shade it by Phase Ratio, so the building itself—not just the Gantt bars—reads as built, in progress, or critical, right alongside the schedule driving its color.

<p align="center">
  <img src="test/image/baseline/schedule_calendar_strip_viewport2d_climate_year_gantt_3d4d.png" width="700" alt="A calendar-strip Gantt chart and Surface Air Temperature graph below a map and a 3D hyperboloid-facade tower, the tower's facade shaded cyan by schedule Phase Ratio, surrounded by varied trees and a few small figures for scale">
</p>

<p align="center"><sub>The calendar-strip Gantt board and the schedule's own linked 3D geometry, shaded by Phase Ratio, in the same frame (<code>command/test/schedule_calendar_strip_viewport2d_climate_year.svs</code>).</sub></p>

See the [scheduling documentation](schedule/README.md) for the full picture.

These analyses can inform early design, option comparison, and design refinement. Depending on the project and the data available, they may help teams identify locations that warrant closer review for uncomfortable solar exposure, excessive shade, overheating or urban-heat-island risk, or seasonal energy and safety concerns—including under selected extreme-weather conditions.

## Model interoperability and imports

SOLARCHVISION-BIM can use existing project geometry as well as geometry created inside the application. Import workflows help bring architectural models, exchange files, meshes, and point-cloud data into a common 3D workspace.

### Supported import formats

| Format | Typical use |
|---|---|
| **IFC** (`.ifc`) | Building Information Modeling (BIM) exchange |
| **gbXML** (`.xml`) | Building and energy-model geometry exchange |
| **OBJ** (`.obj`) | General 3D geometry and mesh exchange |
| **DAE** (`.dae`) | COLLADA 3D scenes |
| **DXF** (`.dxf`) | CAD drawing and geometry exchange |
| **GLB** (`.glb`) | Binary glTF 3D assets |
| **PLY** (`.ply`) | Polygon and vertex-based geometry |
| **LAS** (`.las`) | LiDAR and point-cloud data |
| **STL** (`.stl`) | Triangulated surface and solid-mesh geometry |
| **GeoJSON** (`.geojson`) | GIS/mapping geometry exchange (points, lines, polygons, optionally extruded) |
| **TopoJSON** (`.topojson`) | Topology-encoded GIS/mapping geometry exchange (same geometry as GeoJSON, shared/quantized arcs) |
| **KML** (`.kml`) | GIS/mapping geometry exchange (same geometry as GeoJSON/TopoJSON, XML-based; KMZ not supported) |
| **CityGML** (`.gml`) | 3D city/building-model geometry exchange (LOD0 footprints through LOD2+ semantic surfaces; namespace-prefix-agnostic XML) |
| **Shapefile** (`.shp`) | GIS/mapping geometry exchange (points, lines, polygons, optionally extruded; binary, with sibling `.dbf`/`.prj` read automatically) |
| **SVG** (`.svg`) | 2D vector-drawing geometry exchange (paths, basic shapes; filled shapes import as flat faces, unfilled/stroke-only shapes as polylines) |

Import behavior and the geometry or attributes retained depend on the source format and the contents of the file. Check the imported result before using it for measurement or analysis. A successful geometry import does not necessarily mean that all source BIM properties, classifications, materials, or relationships are preserved.

### GeoJSON / TopoJSON / KML workflow

GeoJSON, TopoJSON, and KML points/lines/polygons are all projected into the project's own local coordinate space around its site location (the same latitude/longitude used for the weather station and sun position), not a separate geodetic coordinate system. Polygons import as flat faces by default; the **Import GeoJSON**/**Import TopoJSON**/**Import KML** options dialog (shared across all three formats) can name a feature property to extrude polygons by (as a height) and a feature property to group/cycle material by, each optional. TopoJSON's own topology (shared/quantized arcs) and KML's own XML structure (a Placemark's `<ExtendedData>`/`<SchemaData>` standing in for a GeoJSON Feature's "properties") are both resolved back into the same plain point/line/polygon geometry GeoJSON carries directly before either import option is applied, so all three formats behave identically beyond their own decoding step. Every import lands in at least one group - the whole file in one, by default, or one per distinct value of the grouping property when that option is used - and, since these three formats are always geographic, each such group is tagged with the site location it was imported against (see [Re-anchoring geo-tagged geometry](#re-anchoring-geo-tagged-geometry-to-a-moved-site), below), so it can be shifted correctly if the site location is moved afterward.

### CityGML workflow

CityGML Buildings (and BuildingParts) are imported by finding every `<gml:Polygon>` inside each one, regardless of how deeply nested it is in a Solid/CompositeSurface/MultiSurface/`boundedBy` wrapper - no explicit LOD-structure parsing is required. A Building with any real LOD1-4 solid/semantic-surface geometry imports every one of those polygons directly as flat faces (already 3D, never extruded); a Building with only a flat LOD0 footprint (`lod0FootPrint`/`lod0RoofEdge`) is extrusion-eligible via the same height-property option GeoJSON/TopoJSON/KML already offer, and CityGML's own `<bldg:measuredHeight>` is exposed as a ready-made `measuredHeight` property for exactly this case. Coordinates default to already-local-planar meters (the common case for real CityGML data, typically in a national/local projected CRS) rather than longitude/latitude - the **Import CityGML** options dialog has its own checkbox to instead project longitude/latitude coordinates the same way GeoJSON/TopoJSON/KML already do, for the less common geographic-CRS case. Unlike the other three GIS formats, this importer is namespace-prefix-agnostic: it matches elements and attributes by their own local name (the part after any `:`), not a hard-coded `bldg:`/`gml:` prefix, since CityGML files are free to declare their own prefix for each namespace. Every import lands in at least one group the same way GeoJSON/TopoJSON/KML's own imports do, but is only tagged with the site location it was imported against (see [Re-anchoring geo-tagged geometry](#re-anchoring-geo-tagged-geometry-to-a-moved-site), below) when that longitude/latitude checkbox is on - already-local-planar geometry has no geographic position of its own to tag.

### Shapefile workflow

Shapefile (`.shp`) points, lines, and polygons are built directly on top of `IMPORT.GEOJSON`'s own geometry handling, so the same height and grouping options apply. When a sibling `.dbf` file with the same base name is found next to the selected `.shp` file, its per-record attributes are read and used for height/extrusion and grouping exactly like a GeoJSON feature's properties; a `.dbf` row marked deleted still leaves its shape in place but contributes no attributes. No `.shx` index file is read (one sequential pass through the `.shp` file is enough), and zipped `.shz` shapefiles are not supported. Point, MultiPoint, PolyLine, and Polygon shapes are supported, including their Z variants (M values, when present, are ignored); MultiPatch shapes are not supported and are skipped. Polygon rings are grouped into faces using the shapefile format's own winding-direction convention: a clockwise ring starts a new outer face, and an immediately following counterclockwise ring is treated as a hole bridged into that face, matching the same hole-handling already used for GeoJSON/TopoJSON/KML/CityGML polygons. Coordinates are imported as already-local planar meters by default, but when a sibling `.prj` file is found its coordinate system is checked and geographic (longitude/latitude) `.prj` files switch the import to the same lon/lat projection used by GeoJSON/TopoJSON/KML/CityGML; either way, the import options dialog shows the detected setting and allows it to be overridden before importing. As with CityGML, every import lands in at least one group, tagged with the site location it was imported against (see [Re-anchoring geo-tagged geometry](#re-anchoring-geo-tagged-geometry-to-a-moved-site), below) only when that detected or overridden setting is longitude/latitude.

### SVG workflow

SVG (`.svg`) `<path>` data and basic shapes (`<rect>`, `<circle>`, `<ellipse>`, `<line>`, `<polyline>`, `<polygon>`) are read directly from the file's own XML, including every `<g>` group's own `transform` attribute - no external library and no reliance on Processing's own `loadShape()` is used, since that built-in SVG loader has no public way to read back a shape's own accumulated transform, which would otherwise silently produce incorrectly-positioned geometry for transform-bearing content. A shape's own fill (inherited from its nearest ancestor when not set directly, defaulting to filled per the SVG specification) decides whether it imports as a flat face or an open/closed polyline; a filled path's additional subpaths are treated as holes, bridged into the first subpath the same way GeoJSON/TopoJSON/KML/CityGML/Shapefile polygons already are. SVG's own downward Y axis is always flipped to match the project's own north-up plane. Curves (cubic and quadratic Bezier) are tessellated at a fixed sampling density; elliptical arc (`A`/`a`) path commands are not supported. The **Import SVG** options dialog has one optional checkbox to group/cycle material by each shape's own `id` attribute (inherited from the nearest ancestor `<g>` when a shape has none of its own), off by default.

### LAS point-cloud workflow

LAS files can be imported as point-cloud data. By default, imported points are meshed into a surface. The **Import LAS** options dialog provides controls to disable meshing, choose a meshing algorithm, and specify a point range. This can be useful when working with large point clouds or when testing a subset before processing the full dataset.

The command interface also provides `IMPORT.LAS` for scripted imports, including an optional maximum point index. The interactive import dialog provides additional point-range controls.

### Import commands

The command line includes dedicated import commands:

```text
IMPORT.OBJ
IMPORT.GBXML
IMPORT.IFC
IMPORT.DAE
IMPORT.DXF
IMPORT.GLB
IMPORT.PLY
IMPORT.LAS
IMPORT.STL
IMPORT.GEOJSON
IMPORT.TOPOJSON
IMPORT.KML
IMPORT.CITYGML
IMPORT.SHAPEFILE
IMPORT.SVG
```

See the [command reference](command/README.md) for command syntax and details.

## 3D modeling, editing, and visualization

SOLARCHVISION-BIM includes its own 3D geometry and scene-editing environment. You can create geometry directly, modify imported models, and add contextual elements for architectural, urban, landscape, and environmental studies.

### Create and edit geometry

The `3D-create` menu provides tools for creating supported objects, including houses, parametric surfaces, boxes, cones, cushions, cylinders, spheres, planes, polygons, extrusions, surfaces, polylines, points, trees, people, and cameras.

<p align="center">
  <img src="test/image/baseline/fxy_phase_ratio.png" width="700" alt="Five rows of parametric surfaces and primitive solids—domes, saddles, a torus, a helicoid, a Scherk's surface, a seashell, a torus knot, and more—shaded by phase ratio">
</p>

<p align="center"><sub>Every <code>Parametric</code> surface preset the app supports, plus a row of ordinary solids, shaded by phase ratio (<code>command/test/fxy_phase_ratio.svs</code>).</sub></p>

Use the selection and editing tools to work with objects and their components:

- **Select:** Select objects and supported geometry elements.
- **Alter and modify:** Adjust object position, orientation, dimensions, and other available properties. For a selection of vertices specifically, the `3D-modify` tools also include **Relax** (pulls each vertex toward its neighbors' average position), **Skew** (shears the selection along one axis per meter offset along another), **Twist** (rotates it per meter offset from its own center), and **Bend** (curves it along a circular arc per meter offset)—each driven by its own set of spinners, and composable together. While any of Skew/Twist/Bend has a nonzero value set, the selection's bounding-box gizmo previews the combined Skew→Twist→Bend effect live—bowing and shearing its own edges to show what committing the change would do—before anything is actually applied to the geometry. A matching "Selected Group" variant of each (Relax/Skew/Twist/Bend) is also available for a selection still at the group level—it expands the group to its vertices first, then applies the modifier, so there's no separate conversion step.
- **Match and align:** Align objects and geometry using the available matching tools.
- **Group and organize:** Work with groups, layers, visibility, and materials.
- **Inspect and navigate:** Use cameras and viewport controls to examine the model from different perspectives.

<p align="center">
  <img src="test/image/baseline/tiling_area.png" width="700" alt="A 4x3 grid of flat panels, each covered in a different tiling pattern—square, hexagon, Cairo, rhombille, trihexagon, snub square, and more—colored by resulting tile area">
</p>

<p align="center"><sub>Every supported surface-tiling pattern, colored by each resulting tile's own area—useful for screening, shading-device, or panel-layout studies (<code>command/test/tiling_area.svs</code>).</sub></p>

### Undo and redo

Undo and redo are available across several parts of the application, so changes can be reversed in the context where they were made. The supported histories cover:

- **3D scene:** changes to model geometry and scene objects.
- **3D viewport:** changes to the 3D view and its viewport state.
- **Geographic stations:** station selection and related station-state changes in the World view.
- **2D study graph:** changes to the study graph and its 2D viewport state.

The 3D scene, 3D viewport, station, and study-graph histories are distinct; an undo or redo operation applies to the relevant context rather than treating every interaction as one undifferentiated history. The general keyboard shortcuts documented here include:

| Shortcut | Action |
|---|---|
| `Ctrl+Z` | Undo a model change |
| `Ctrl+Y` | Redo a model change |
| `Ctrl+Shift+Z` | Undo a viewport change |
| `Ctrl+Shift+Y` | Redo a viewport change |

Additional context-specific undo/redo commands are available for the other supported histories. The exact operation that is reversed depends on the active context and command.

### Properties: editing an object's own typed fields

Beyond the generic material/layer/visibility/weight properties shared by most objects, many object categories also carry their own category-specific typed fields—a tree's branching parameters, a placed figure's file index, a camera's field of view and nudge step sizes, a section's render resolution, a solid's per-axis shape exponent. These are genuine typed fields on the object itself (not freeform JSON—see Extra Params below), the same fields each category's own creation tool (Form, Figure, and so on) sets a starting value for.

The **Properties → Modify Selected** rollout panel exposes whichever of these fields apply to the current selection, using the same bounded spinners the creation tools use, bound directly to the selected object's own value instead of a creation default. Position, rotation, and scale are deliberately left out here since **Transform** already edits those for any category. Coverage so far: Face, Polyline, Model1D (tree), Model2D (figure), Solid, Camera, and Section each have their own fields; Group has none of its own yet (a group's position/rotation/scale pivot is Transform's job, and a group's other properties live on its members instead).

Face, Polyline, Model1D (tree), Model2D (figure), and Solid also carry a **Phase Ratio** field—a 0–1 completion fraction for tracking construction/build-out status, independent of Visibility and not folded into Extra Params (unlike Visibility, it has no existing cross-category meaning to collide with). New objects always start at 1; Phase Ratio is set afterward, per object, the same way Material/Layer/Weight are—there's no auto-ranking tool for it outside Faces' own Auto Phase Ratio Selected Faces. Scene Explorer's "Filter by phase ratio" range filter (below) reads this same value across all five categories.

It's active for any selection of one or more objects. A selection that mixes categories—say, a group containing both trees and faces—is handled by showing the *union* of every category present: one spinner block per category (1D models, 2D models, Faces, Polylines, Solids, and so on), each labeled with how many objects of that category are actually selected, so a single mixed selection can be edited in one place rather than needing to be split apart first. Selecting nothing at all shows guidance instead. Within any one category's own block, each spinner starts from the first matching object's own value; if that category's selection doesn't already agree on the field, " (various)" is appended to its caption so the mismatch is still visible even though the spinner itself has to show some concrete number. Committing a change through any spinner—by arrow, drag, or typed entry—writes that same value to every object of that category in the selection at once, in a single undo step, the same "always absolute, never a per-object delta" rule **Extra Params → Bulk Edit** (below) already uses for its own multi-object edits.

Every field here also has a direct command-bar equivalent: [`Reassign <Field> <value>`](command/docs/other-menu-commands.md#reassign-typed-value-property-edits) writes that exact value to the whole current selection immediately, no mouse involved—the same thing a spinner commit does, just reachable from a script. Several of the same fields are *also* reachable the existing [object-property](command/docs/other-menu-commands.md#object-property-tools-pick--change--assign) way (`Change <property>`/`Assign <property>`, e.g. `Layer`, `Weight`, `DegreeMax`, `Power`), which instead switches the active tool and applies a value by click-and-drag or by reapplying the current creation default—`Reassign` is a distinct, typed-value path alongside that one, not a replacement for it.

### Properties: Defaults—reviewing the last Create or Modify tool you used

Most menu items under **Create** and **Modify** run the moment they're clicked: a Create item arms a click-to-place tool using whatever creation defaults are already set elsewhere (Form, Figure, Entourage, and so on), and most Modify "Assign" items likewise arm a tool that writes the current defaults onto whatever is clicked or dragged next. Reaching the right default usually means visiting its own rollout tab first, then coming back to the menu—two trips for one operation.

The **Properties → Defaults** rollout panel collapses that into one stop, without changing when any menu item actually runs: every Create/Modify item still arms/runs the instant it's clicked, same as always, from any tab. For a curated set of those items, clicking them also quietly notes which one ran; this tab shows just that operation's own relevant fields—the same bounded spinners their usual home uses—so they can be adjusted right there, for the next time the same (or another) click of that item is made, without a trip to Form/Figure/Entourage and back. There's no confirm button and no separate "staged" state to commit: whatever's shown here is live and already in effect, exactly like editing the same field anywhere else. Selecting a different tracked item replaces which one is shown; a selection made from another tab entirely still updates what Defaults will show once it becomes the one showing.

Coverage: every basic Create shape that takes creation defaults at all (Box, Cone, Pyramid, Plane, Polygon, Crown, Extrude, Icosahedron, Tetrahedron, Dodecahedron, House1–3, Polyline, Spline, Arc, Surface, Person, 2D-Tree, 1D-Tree, the sphere/cylinder/cushion/octahedron superellipsoid presets, and all 30 F(x,y) parametric-surface items), and Modify's "Assign" items for the same fields (Seed/Material, Tessellation, Layer, Visibility, DegreeMax, TrunkSize, LeafSize, and the combined Model1DsProps). A few items are deliberately left out because there's nothing of their own to show: Vertex, Camera, Solid, and Section take no creation defaults at all; Assign Pivot reads from the current selection's own pivot at click time rather than a stored default; and each parametric-surface item's own shape identity (which formula it draws) isn't itself editable here, only its shared grid-resolution fields and, for the shapes that have one, that shape's own extra knob(s): Torus (outer and inner ring radius), Dome Surface (frequency), Egg-Crate Surface (amplitude), Paraboloid Dome (depth scale), Hyperboloid of Revolution (height scale), Helicoid (turns), Catenoid (its own independent height scale), Conoid (its own independent rail and arch y-positions), Tractricoid (its own independent t-max), Scherk's Surface (domain half-width), Dini's Surface (its own independent t-max, plus twist pitch), Monkey Saddle (its own coefficient), Seashell (turns, growth curvature, height scale, and its own outer and inner ring radius - replacing a single tube ratio, same "two radii instead of one ratio" change Torus got), Torus Knot (main-axis/hole winding counts, its own independent outer and inner centerline-path radius, and solid strand thickness), Supertoroid (outer and inner ring radius, plus independent tube and ring superellipse roundness exponents - both defaulting to 1, which reduces exactly to an ordinary Torus), and Enneper Surface (its own parameter-domain extent). Hyperboloid of Revolution/Catenoid and Tractricoid/Dini's Surface each used to share one underlying constant per pair, and Conoid's own rail/arch y-positions used to be one fixed symmetric pair; each shape (or end) now has its own independent default instead, so adjusting one never silently changes the other's. The five superellipsoid presets (Box/Octahedron/Sphere/Cylinder/Cushion) likewise each have their own independent power exponents now rather than sharing one mutable triple that got overwritten with a fixed preset on every click, so switching between shapes—or coming back to one later—never loses an edit made to another. Double Cone, Rounded Barrel, Pinched Hourglass, Twisted Paraboloid, Morphing Superellipse Volcano, Quartic Double Saddle, Product-Sine Ripple, Lissajous Pillow, and Four-Spike Crater (n=22-30) are covered here too for their shared grid-resolution fields, but not yet for their own extra knob(s) (where they have one) - unlike every parametric-surface knob above, those aren't wired into a `Creator ...` default yet, only into the scripted [`Parametric`](command/docs/core-commands.md#object-creation) command's own one-off override keys.

Modify's "Pick" items work the other way around: picking reads a value *from* whatever is clicked next, so there's nothing to review beforehand—the tool arms immediately, same as always. What Defaults adds here is purely visibility: the panel shows a prompt to click an object, then switches to showing the picked value once a pick actually lands, so the result of a Pick operation is visible in the same place its Assign counterpart would be, without needing to flip to that field's own tab to see what got picked.

### Extra Params: arbitrary metadata on any object

Beyond its built-in properties (material, layer, visibility, and so on), any object—face, polyline, 1D/2D model, solid, group, camera, or section—can also carry its own freeform set of named key/value fields, stored as JSON. This is useful for anything the application doesn't already model directly: an IFC-style classification, a status flag, a project-specific identifier, or any other metadata worth keeping attached to an object through save/load, export, and undo/redo.

The **Extra Params** rollout panel (see [Settings rollout panel](#settings-rollout-panel) above) provides three tabs, each suited to a different selection size:

- **Selected Entity:** View and edit one object's own metadata—add a key, change a value, remove a key, or drill one level into an object-valued key's own children. Active when exactly one object is selected.
- **Bulk Edit:** Edit the keys shared by every object in a multi-selection at once. A key with the same value on every selected object shows that value directly; a key present everywhere but with differing values shows a "various" placeholder, and typing a new value applies it to every selected object uniformly.
- **Assign Missing:** Fill in a key that's present on *some* of a multi-selection but missing from others—typing a value writes it only to the objects currently missing that key, leaving the rest untouched.

To remove this metadata rather than edit it, **Strip ExtraParams Selection** and **Strip ExtraParams Scene** (in the `Delete` menu) blank it out for the current selection, or for every object in the project regardless of selection. Like every other action here, both are undoable with `Ctrl+Z`.

The same reading/writing is available from the command bar as `EXTRAPARAMS.SET`/`EXTRAPARAMS.REMOVE`—see the [command reference](command/docs/core-commands.md#extra-params) for syntax.

### Visualization

The 3D environment supports perspective and orthographic views, surface and edge display, materials, layers, and analytical overlays. Switch between available shading and impact views to inspect geometry, solar exposure, and environmental results.

<p align="center">
  <img src="test/image/baseline/south-west-shade.png" width="700" alt="A house with trees viewed from the south-west under Shade.Viewport mode, its own cast shadows baked directly onto the ground, next to a world map of available weather stations">
</p>

<p align="center"><sub><code>Shade.Viewport</code>—the pre-baked per-pixel render applied back as the model's own shading, cast shadows included (<code>command/test/views.svs</code>).</sub></p>

Once the sun sets, the sky dome shows a real night sky rather than a procedural pattern: a Milky Way photo texture that rotates correctly through the night around the celestial pole—fixed stars overhead, everything else turning with them—tilted to the real ~60.2° angle between the galactic and ecliptic planes. Mercury, Venus, Mars, Jupiter, and Saturn appear individually in that same sky, each at its own real orbital position for the project's current date and time, and can be shown or hidden together from the **Visibility** menu's **Show/Hide Planets**. It's the same astronomy driving the Sun/Moon/planets ephemeris export and the Moon-phase-based spring-tide scheduling described elsewhere in this document—not a separate decorative layer.

### Calibrated shading at multiple levels

SOLARCHVISION-BIM provides complementary shading and solar-impact calculations at several spatial and display levels. These include global calculations based on surface orientation and inclination, vertex-level evaluation, pixel-level evaluation in a camera render, and calculations on model sections. The methods are calibrated to produce results that agree across these representations, allowing a study to be inspected at different levels of detail without treating each display method as an unrelated analysis.

The appropriate method depends on the study and the desired representation: global orientation/inclination analysis provides a surface-level view; vertex-level calculations resolve variation across model geometry; pixel-level camera rendering provides a view-dependent image; and section-based calculations support inspection of selected cuts through the model—see **Sections**, below.

### Sections: the shape-exact cutting plane

If one object in SOLARCHVISION-BIM deserves to be singled out, it's the **Section**—a flat analysis plane you place and orient freely in the model, used for solar- and solid-impact baking, shadow casting, and sectional views. It's the one tool built to cut through a design at exactly the angle a question calls for, rather than along a fixed axis.

<p align="center">
  <img src="test/image/baseline/solar-impacts-on-sections.png" width="700" alt="Solar impact baked and processed on three independently oriented sections cutting through a scene with trees">
</p>

<p align="center"><sub>Solar impact prebaked and processed on three sections, each at its own orientation (<code>command/test/sections.svs</code>).</sub></p>

- **Any orientation.** A section is positioned and oriented by three independent rotation angles—the same Euler convention used throughout the application—so it can lie flat, stand vertical, or tilt to follow a sloped roof or an angled façade, not just the flat-or-vertical cases a simpler cutting plane would be limited to.
- **Any shape, exactly.** A section's outline is a polygon with as many corners as the question requires: a triangle, a quadrilateral, a pentagon, a hexagon, or beyond. The shape is stored and used as the *real* polygon—not approximated by its bounding rectangle—so the 3D-viewport fill, the exported OBJ/HTML geometry, the baked impact texture, and on-screen picking/selection all agree on precisely where the section starts and stops.
- **Built from the model itself.** Convert any selected face—flat or sloped, three-sided or many—directly into its own section with **Face ▸ Section**, carrying over that face's real shape and plane. A section can also be placed with a single click in the 3D view, or created precisely from the command bar:

  ```text
  Section x=? y=? z=? rx=? ry=? rz=? resX=? resY=? x1,y1 x2,y2 x3,y3 etc.
  ```

- **Where it pays off.** Sections are what the **SOLARCHVISION all sections** render action processes in one pass (see below)—the one calibrated shading level, among the four described above, built to follow an irregular cut through a building, courtyard, or landscape feature at its real shape, rather than describing a surface or a camera view.

See the [command reference](command/docs/core-commands.md#section-creation) for the full `SECTION` syntax and related editing commands.

### Render viewport: pixel-exact camera rendering

Sections cut through the model at an exact shape and angle; **SOLARCHVISION current viewport** does the equivalent job for the camera itself. One click, pinned to the bottom of the rollout panel in bold amber so it's never far from reach, drives a genuine per-pixel ray cast from the live camera—not an interpolation across triangle vertices—so every pixel on screen resolves its own occlusion and solar/solid impact exactly as that camera sees it:

1. **Pre-bakes the view.** Casts a ray through every screen pixel (rebuilding camera-facing billboards—trees, people—first, so they're correctly accounted for), then saves the resulting direct- and diffuse-radiation images.
2. **Clears any leftover shading overlay**, so the render shows the model itself rather than a stale grayscale preview left over from an earlier pass.
3. **Jumps straight to the matching Skin Potential graph**—Active or Passive, whichever the current study is set to—so the pixel-level result is immediately there to read.

<p align="center">
  <img src="test/image/baseline/skin-active.png" width="700" alt="A stepped building with trees and figures, pixel-exact shaded by Active Potential in kW per square meter, with a month-by-month thumbnail strip and the matching Skin Potential graph below it">
</p>

<p align="center"><sub>The render viewport's own pixel-exact Active Potential bake, with the matching Skin Potential graph it jumps to (<code>command/test/skin.svs</code>).</sub></p>

It's the finest-grained of the four calibrated shading levels introduced above: global and vertex-level analysis describe a surface, a Section describes an arbitrary cut through the model, and the render viewport describes exactly what the camera would see, pixel by pixel.

Its sibling action, **SOLARCHVISION all sections**, runs that same bake-and-process workflow across every prepared [Section](#sections-the-shape-exact-cutting-plane) instead of the camera view. Between the two, a one-click action is available for whichever representation a study needs—the current camera's exact view, or an arbitrary cut through the model—without hand-sequencing the separate preparation and processing steps each used to require.

Internally, this bake runs in two passes: a parallel first pass casts every pixel's own ray, then a second, single-threaded pass re-casts just the handful of pixels that first pass flagged as suspect—isolated from their own neighbors in a way a real edge never is—and repairs only those, rather than re-running the whole frame. The same detect-then-repair shape, applied to a very different kind of parallel work, is what keeps `grib2_solarchvision`'s own daily forecast export resilient to an isolated server timeout; see [Related projects](#related-projects) for that side of it.

## Design, construction, and operation

SOLARCHVISION-BIM's core purpose is solar-climatic design and analysis at every scale—but because geometry, site location, and long-term and forecast climate data already live in one model, that same model also carries a project across its design, planning, construction, and operation lifecycle, built fresh rather than bolted on from an outside project-management tool. A few highlights:

- **Draft a schedule as you design.** Select Faces or Polylines and `Draft Schedule From Selected Faces`/`...From Selected Polylines` turn their own real-world area or length into Activity durations directly (via a project-wide production rate), so the schedule moves when the design does.
- **Calendars that read real climate and forecast data.** `GenerateClimateSeason` derives working/non-working seasons from actual long-term CWEEDS or Typical-Year data by threshold (a real freeze-risk window, not a guess at "winter"), and `RefineCalendarSeasonWithEnsembleForecast` lets live NAEFS ensemble forecasts sharpen that long-run pattern for specific upcoming dates as better data arrives.
- **Spring tide blackouts, from the same Moon the sky already models.** `GenerateSpringTideExceptionDays` blocks a coastal site's own schedule around each spring tide (new/full moon) in a date range, computed from the same lunar-phase model driving the Moon's own sky position—not a disconnected tide calculation bolted on afterward.
- **Tessellating the plan, not just the geometry.** `ParallelizeActivity` forks an Activity into concurrent parallel branches, and `SplitActivity` splits one into pieces—the schedule-side counterpart to subdividing a Face, applied to a unit of work instead of a unit of geometry.
- **Try a resequencing before you trust it.** `Attempt Write Reduce Duration/Overallocation Candidates` search a selected WBS subtree for better Resource-priority orderings and write every improving option to disk, ranked—nothing touches the live schedule until a separate, explicit `Attempt Revise Schedule From Candidate` step applies the one you pick.
- **4D spatio-temporal clash detection.** Flags geometry that's both close in space and overlapping in scheduled time, rather than checking either alone.
- **Select and visualize status at a glance.** A dedicated, color-coded `%` menu puts one-click selection of every Critical, Delayed, Completed, Not Started, In Progress, or On Hold entity in the project right in the menu bar, tied to the schedule's own current date.
- **Critical path and Gantt, recomputed live.** `Compute Critical Path` is a one-shot, calendar-aware pass that marks every Activity's float and critical status without writing anything to the project file, feeding straight into the `%` menu and a Gantt chart that redraws progress, baseline comparison, and overallocated days fresh each time.

See the [scheduling documentation](schedule/README.md) for the full picture, and the [command reference](command/README.md) for exact syntax.

## Geographic context and site modeling

A design model is more meaningful when considered in its real geographic context. SOLARCHVISION-BIM provides a World view with geographic positioning, map imagery, station locations, and terrain visualization.

The geographic subsystem supports latitude/longitude positioning, map projections, map tiles, station locations, zoom levels, and terrain context. Some geographic features, including terrain mesh and terrain texture, require an API key.

<p align="center">
  <img src="test/image/baseline/terrain-mesh-and-texture.png" width="700" alt="Real terrain mesh rendered under a troposphere overlay, with the matching NAEFS 43-member ensemble-forecast sun-path and temperature graphs below it">
</p>

<p align="center"><sub>Terrain mesh loaded from real site data, with a 43-member NAEFS ensemble forecast driving the study graphs below it (<code>command/test/terrain.svs</code>).</sub></p>

### Building and tree context from map data

The repository includes scripts for generating 3D building massing around a specified geographic location:

- **OpenStreetMap (OSM):** Python and JavaScript implementations can retrieve building footprints and tree locations through the Overpass API.
- **Overture Maps:** A Python script can retrieve building data from Overture Maps. Optional tree data can be sourced from OpenStreetMap.

The scripts generate geometry in a local projected coordinate system and can produce OBJ models and native SOLARCHVISION `.svs` geometry scripts. The generated context can include extruded building massing, a ground reference, and tree objects where source data is available.

Building heights depend on available source attributes and fallback settings. The generated massing is intended for contextual modeling, not as a surveyed or construction-accurate representation. Data coverage, completeness, licensing, and attribution requirements depend on the source.

For setup, dependencies, command-line options, and details about the generated files, see the [3D building import documentation](import/README.md).

### Explore the map interactively

The World view's map responds to the mouse directly, without going through a menu:

- **Hover** over the map to see the short name of whichever weather or climate station(s) are nearby, without clicking. When zoomed out over a dataset with many stations, the list is automatically kept short, with a note of how many additional nearby stations were left out rather than listing them all.
- **Right-click** sets the project location to the clicked point and zooms in to confirm exactly where it landed.
- **Left-click** pins that same nearby-station list in place instead of it following the mouse, so you can look elsewhere while it stays visible. A pinned list stays attached to the real-world location it was pinned at as the map is panned or zoomed, rather than to a fixed spot on screen, and is removed automatically once that location is no longer part of the visible map.
- **Drag** pans the map once zoomed in past the initial view.
- **Scroll** zooms the map in or out.

A left-click pins a hover point the same way on a study graph, and in the 3D view while the solar-impact overlay is showing; a right-click never pins one in any of these. Press `ESC` to remove the most recently pinned point. Pinned hover points are saved and restored along with the project, by both the regular Save/Open workflow and the in-session Hold/Fetch scene snapshot.

### Re-anchoring geo-tagged geometry to a moved site

The project keeps a running history of every real-world position (`Location` rollout panel's `Latitude`/`Longitude`) the site has held during a session - right-clicking the map to move it, loading a different weather station, or otherwise changing location each add an entry, numbered in the order first visited; moving back to a position already visited reuses that same number rather than adding a duplicate. A group of geometry created from the command line with `BEGINNEWGROUP`'s own `geo=1` option, or brought in by a geo-referenced import (GeoJSON, TopoJSON, KML, and - only when their own longitude/latitude option is in effect - CityGML and Shapefile), is tagged at creation time with the site position it was built against.

If the site is moved afterward, the `REANCHORGROUP` command shifts the currently selected geo-tagged group to match - translating every member of the group (however it was built or added to) by the same offset the site itself moved by, and marking the group as up to date again. The `GOTOGEOREF` command jumps the site directly back to any earlier numbered position in its history, the same as moving the station there by hand. See the [command reference](command/README.md) for the exact syntax of all three.

## Weather, climate, and geographic data

Use the `Location` menu to select a project location and load or download supported weather and geographic data. EPW/TMY data are used by default when available. Other supported sources and workflows include:

- **CWEEDS:** Multi-year engineering climate data for Canadian locations.
- **CLMREC:** Supported climate-record data.
- **NAEFS:** Ensemble forecast data for exploring a range of forecast scenarios.
- **SWOB:** Meteorological observations.
- **HRDPS/GDPS forecast imagery:** Available through the atmospheric visualization workflow where configured.

<p align="center">
  <img src="test/image/baseline/north-west-materials.png" width="700" alt="A world map covered in red markers for available weather and climate stations across North America, next to a materials-shaded building with trees in the 3D view">
</p>

<p align="center"><sub>Available weather/climate stations across North America, next to a materials-shaded scene (<code>command/test/views.svs</code>).</sub></p>

Coverage and availability vary by location and workflow. For Canadian CWEEDS data, consult [Engineering Climate Datasets](https://climate.weather.gc.ca/prods_servs/engineering_e.html). CWEEDS files are expected under `input/climate/CWEEDS/`.

### Check data before interpreting results

Confirm the source, geographic representativeness, time coverage, units, missing values, and processing assumptions. Typical weather years, historical records, recent observations, deterministic forecasts, and ensemble forecasts describe different aspects of environmental conditions and should not be treated as interchangeable.

A typical weather file is useful for many building-energy workflows, but it does not represent every possible weather pattern or extreme. A forecast is not a climate projection, and a single observation station is not automatically representative of the project site.

Solar quantities need particular care. A dataset may not provide solar radiation directly, or may provide it at a coarser time step than the analysis requires. Some workflows may derive direct and diffuse solar components from other forecast parameters or estimate hourly values from coarser intervals. Such values are **derived estimates**, not direct measurements; they depend on the source data, method, and assumptions.

When using estimated or interpolated data, document the source variables, time step, assumptions, and uncertainty.

### Match solar studies to the design question

The appropriate study depends on the design stage and the question being asked. A quick sun-path review can help with orientation, while time-dependent studies using representative weather or climate data can reveal seasonal patterns that a single date or image may miss.

For building-skin and urban-fabric studies, where the required inputs and workflows are available, hourly analysis over a year—or comparison across multiple years—can help distinguish recurring patterns from conditions tied to a particular period.

When comparing design alternatives, consider:

1. **Surface orientation and inclination.** Compare relevant façades, roofs, canopies, and other surfaces.
2. **Direct and diffuse components.** Where supported, consider these separately before interpreting global solar exposure.
3. **Shading and surrounding geometry.** Review how building form, adjacent buildings, trees, and other obstructions alter solar access.
4. **Seasonal context.** Compare periods when solar gains may be useful with periods when exposure may contribute to overheating or other undesirable effects.
5. **Variability and extremes.** Alongside averages, inspect relevant extremes and probabilities when the available dataset supports them.

Before comparing results, record the site and orientation, dataset and period, whether solar values are measured or derived, temporal resolution, selected statistic or forecast members, and relevant assumptions. Compare like with like and state limitations when presenting findings.

## Modeling and analysis workflow

### Create or import a scene

Use the `3D-create` menu to add supported objects, or import existing geometry using one of the supported formats described above.

After choosing an object type, click in the 3D view to place it:

- **Right-click:** Place the object on the land surface.
- **Left-click:** Place the object on the surface of an existing 3D model.

Default creation parameters are available under `Geometries & Space` → `Create`. Use `3D-select`, `3D-alter`, `3D-modify`, and `3D-match` to select, adjust, modify, and align objects.

### Choose and interpret a study

Start with an available study in the `Analysis` menu. General studies include wind patterns, orientation potential, hourly sun position, and annual sun paths, with active and passive variants where offered.

Use the `3D-shade` menu to change the visualization, including options such as `Shade Global Solar` where available. Move through time to see how the display changes. Interpret colors and values according to the selected layer and its units; different layers can represent different environmental quantities.

### Compare hours, days, years, and scenarios

The **Case Bar** sits above the command bar. Its range controls let you select:

- **Hours** within the available data period.
- **Days** to include in the study.
- **Scenarios** for ensemble forecasts, or **Years** for multi-year climate input.

Use a left-click to set the start of a range and a right-click to set its end. Available statistical choices include minimum, average, maximum, the 25th, 50th (median), and 75th percentiles, plus `Leaning Low`, `Well-tempered`, and `Leaning High`—three scenarios unique to SOLARCHVISION (see [Statistical scenarios, built from real data](#statistical-scenarios-built-from-real-data)).

These options are not interchangeable: choose the statistic or scenario selection that matches the question being investigated.

### Save and export

Use the application's project save/load functions to retain supported scene and study information, including pinned hover points and the study graph's zoom/pan view. Available export workflows include:

- **OBJ:** Export scene geometry, including polylines as `l` (line) elements—closed polylines repeat their first vertex to close the loop.
- **OBJ time-series:** Export geometry at different hours.
- **OBJ date-series:** Export geometry at different days.
- **LAS:** Export the positions of points in the scene as a point cloud.
- **RAD:** Export Radiance geometry.
- **SCR:** Export an AutoCAD script.
- **DXF:** Export scene faces as 3DFACE entities (or, for a face with more than 4 corners, a fan-triangulated polyface-mesh POLYLINE) and polylines as 3D POLYLINE entities, each entity's own material and layer folded into one composite DXF layer name.
- **STL:** Export scene faces as triangles (fan-triangulated for any face with more than 3 corners), each with a computed facet normal. STL has no line element, so polylines are not included.
- **PLY:** Export scene faces (as arbitrary-sized polygons, no triangulation needed) and polylines (as a run of 2-point edges) over one shared, deduplicated vertex list.
- **GeoJSON:** Export scene faces as Polygon features and polylines as LineString features, geo-referenced back to real longitude/latitude around the project's own site location.
- **KML:** Export scene faces as Polygon Placemarks and polylines as LineString Placemarks, built directly on the same geo-referencing as the GeoJSON export above.
- **CityGML:** Export scene faces as Buildings (one per face), each carrying a flat Polygon surface in its own local coordinates (no longitude/latitude projection).
- **Shapefile:** Export scene faces as a PolygonZ shapefile and, if any polylines are present, a second PolyLineZ shapefile, both geo-referenced like the GeoJSON export above and accompanied by a WGS84 `.prj` file.
- **TopoJSON:** Export scene faces and polylines the same way the GeoJSON export above does, each as its own named object with its own arc(s) in a shared topology (no arc sharing between objects, since this app keeps no boundary-adjacency data to exploit for it).
- **HTML:** Export through the available HTML workflow.
- **Sun/Moon/planets/stars ephemeris (EPHEMERIS):** Not scene geometry—a UTC time series of computed Sun and Moon positions (declination, hour angle, altitude, azimuth, plus Moon phase/illuminated fraction for the Moon and a low-sun-glare flag for the Sun) plus all eight planets, Mercury through Neptune (right ascension, declination, altitude, azimuth, distance, via real orbital mechanics), plus six bright stars—Polaris, Sirius, Vega, Arcturus, Betelgeuse, and Rigel (right ascension, declination, altitude, azimuth, each precessed from its own J2000 catalog position)—over a date range, at the station's own position or an explicit latitude/longitude, plus one daily summary of civil/nautical/astronomical dawn and dusk, sunrise/sunset, a darkness/moonlit-hours breakdown of each night, and the day's morning/evening low-sun glare windows, written as an `<ephemeris>` XML file.
- **Image capture:** Record viewport frames in PNG, JPG, TIF, or BMP formats using the command interface.

These formats serve different purposes; check the target application's documentation before relying on an export for downstream production work.

## Keyboard shortcuts

Shortcuts may behave differently when a text field or the command bar has focus.

### General

| Shortcut | Action |
| --- | --- |
| `TAB` | Accept the ghost-text completion showing in the command bar, if any (see below); otherwise show or hide the command bar, or advance to the next spinner edit when in progress |
| `ESC` | Cancel an in-progress spinner edit; otherwise close an open menu, cancel console input, cancel an open pick list, cancel viewport shading, or remove the most recently pinned hover point—whichever applies |
| `Ctrl+Z` | Undo model change |
| `Ctrl+Y` | Redo model change |
| `Ctrl+Shift+Z` | Undo viewport change |
| `Ctrl+Shift+Y` | Redo viewport change |
| `?` | Show the keyboard map: a full on-screen keyboard overlay (also reachable from the new **G**uide menu). Hover any key to see what it does; click outside it or press any key to dismiss |
| `Ctrl+?` | Show the mouse guide: an on-screen overlay with a touchpad diagram for each main view (World map, Study graph, 3D view, also reachable from the **G**uide menu). Hover a touchpad to see everything its left-click, right-click, drag, and scroll do in that view; click outside it or press any key to dismiss |
| `a` / `A` | Switch between **a**ctive and passive impact views in the 3D view |
| `s` / `S` | Change the **s**ky scenario: all data, sunny, partly cloudy, or cloudy |
| `d` / `D` | Change the impact-display **d**ay in the 3D view |

Hovering a menu item—by mouse, or by moving the selection with the arrow keys once a menu is open, so keyboard-only navigation gets the same help a mouse does—shows a one-line description of what it does in the command bar's hint line, where one is available; hovering a toolbar icon appends the same description to its own green helper text. While typing in the command bar, a dimmed completion of the shortest matching command name appears after the cursor; press `TAB` to accept it, or keep typing to ignore it. Submitting a command name that isn't recognized suggests the closest registered one it could find, if any, as `Did you mean "..."?`.

### Camera and view navigation

| Shortcut | Action |
| --- | --- |
| `` ` `` / `~` ([backtick] / [tilde]) | Cycle through world-view zoom levels |
| `+` / `-` ([plus] / [dash]) | Zoom the 3D view in or out |
| `Ctrl+,` / `Ctrl+.` (Ctrl+[comma] / Ctrl+[dot]) | Move the camera closer to or farther from the selection |
| `,` / `.` ([comma] / [dot]) | Move the camera closer or farther |
| `2` / `8` | Rotate the camera up or down |
| `4` / `6` | Rotate the camera left or right |
| `1` / `3` | Move the camera left or right |
| `7` / `9` | Move the camera up or down |
| `5` | Aim the camera at the selection, or the origin if nothing is selected |
| `0` | Move the camera closer |
| `/` / `*` ([slash] / [asterisk]) | Move the camera toward or away from the selection |
| Arrow keys | Rotate the camera around the selection |

The 3D view's own mouse behavior (what left-drag, right-drag, and scroll each do) depends on which navigation tool is currently active, so it isn't one fixed table the way a keyboard shortcut is—press `Ctrl+?` for the full, always-current mouse guide instead.

### Selection, model, and time

| Shortcut | Action |
| --- | --- |
| `DELETE` | Delete selected items |
| `Shift+UP` / `Shift+DOWN` | Move, rotate, scale, or adjust selection properties, depending on the active control |
| `c` / `C` | Switch to available **c**ameras in the scene |
| `ENTER` | Rebuild global and vertex solar-energy/impact data |
| `SPACE` | Advance time and shade the view |
| `BACKSPACE` | Move time backward and shade the view |
| `Alt+RIGHT` | Advance month |
| `Alt+LEFT` | Rewind month |
| `Alt+UP` | Advance time |
| `Alt+DOWN` | Rewind time |
| `t` / `T` | Change the forecast **t**ime used for atmospheric visualization |

### Time graphs and layouts

| Shortcut | Action |
| --- | --- |
| `Ctrl+UP` / `Ctrl+DOWN` | Change the weather layer in the hourly graph |
| `Ctrl+LEFT` / `Ctrl+RIGHT` | Change the impact layer in the daily graph |
| `Ctrl+PAGE_UP` / `Ctrl+PAGE_DOWN` | Switch among numbered layouts available in `Setup` |
| `Ctrl+;` (Ctrl+[semicolon]) | Show or hide the impact summary |
| `Ctrl+'` / `Ctrl+"` (Ctrl+[apostrophe] / Ctrl+[quote]) | Adjust the hourly graph's vertical scale factor |
| `<` / `>` ([less than] / [greater than]) | Change the number of joined days |
| `(` / `)` ([open paren] / [close paren]) | Change the number of displayed days |
| `[` / `]` ([left bracket] / [right bracket]) | Change the horizontal interval of the probability graph |
| `{` / `}` ([left brace] / [right brace]) | Change the vertical interval of the probability graph |
| `v` / `V` | Show or hide raw **V**alues on the hourly graph |
| `b` / `B` | Show or hide proba**B**ilities on the hourly graph |
| `n` / `N` | Show or hide the averaged "**N**ormal" line on the hourly graph |
| `m` / `M` | Show or hide the **M**in/**M**edian/**M**ax statistical range bands on the hourly graph |
| `Ctrl+=` / `Ctrl+-` (Ctrl+[equals] / Ctrl+[dash]) | Zoom the study graph in or out |
| `=` ([equals]) | Reset the study graph's zoom and pan to the initial view |
| `Ctrl+Shift+UP` / `Ctrl+Shift+DOWN` / `Ctrl+Shift+LEFT` / `Ctrl+Shift+RIGHT` | Pan the study graph |

The study graph also responds directly to the mouse: scroll the wheel over it to zoom in or out, click and drag to pan, or right-click to reset the zoom and pan to the initial view—no modifier key needed for any of these. Both the zoom level and the pan offset are saved with the project.

## Command bar, scripting, and exports

The command bar is optional. It is useful for setting values precisely, repeating operations, or running commands from scripts. Press `TAB` to show or hide it, or click inside the dark command area at the bottom of the interface.

The command system supports project operations, object creation and editing, camera and view controls, dates, palettes, latitude/longitude, numeric controls, and on/off settings. Commands are not case-sensitive. Use `RUN.SCRIPT` to execute a text file containing commands, commonly with the `.svs` extension.

Examples:

```text
OPEN
SAVE
IMPORT.IFC
IMPORT.LAS
EXPORT.OBJ
EXPORT.LAS
RUN.SCRIPT
```

See the [command reference](command/README.md) for complete syntax, arguments, and available commands. The [import documentation](import/README.md) describes the OSM and Overture building-context scripts and their generated files.

## Settings rollout panel

Most persistent settings—creation defaults, camera behavior, color scales, export options, and more—live in a single resizable rollout panel, organized as a two-level hierarchy: a row of top-level **parent** categories, each opening onto its own row of **child** panels. By now it's a fairly sprawling animal: 9 parents and 37 child panels in all, each holding a cluster of spinners, toggles, and dropdowns (or, for Scene Explorer, a tree view). When a tab's content runs taller than the panel, a narrow side scrollbar (with up/down buttons and a drag thumb, much like the station picker's own scrollbar) appears along its right edge.

| Parent | Children | Covers |
|---|---|---|
| **Location & Data** | Station · Data Points | The project's site location, and which weather/climate data sources are shown |
| **Time & Scenarios** | Time · Ranges · Filters | Calendar date, sampling ranges, and scenario/temporal filters |
| **Geometry & Space** | Form · Figure · Entourage · Reform · Deform · Transform · Land · Sky · Solar System · View · Solids · Windrose | Creating and editing 3D objects, camera/viewport behavior, and the celestial/terrain backdrop |
| **Visualization Options** | 2D Layout · 2D Palette · Solar Palette · Spatial Palette · Selection · Visibility | Chart layout and color scales, selection indicators, and object visibility toggles |
| **Export Options** | Model · Data · Content | 3D mesh export, 2D chart-data export, and image/PDF snapshot recording |
| **Assessment Options** | Interpolation · Derived Data · Simulation | Interpolation weighting, derived analysis layers, and solar/wind impact-simulation setup |
| **Properties** | Modify Selected · Defaults | Editing the selected object's own typed fields directly, and reviewing the last-used Create or Modify tool's own fields (see [Properties](#properties-editing-an-objects-own-typed-fields) and [Defaults](#properties-defaultsreviewing-the-last-create-or-modify-tool-you-used) above) |
| **Extra Params** | Selected Entity · Bulk Edit · Assign Missing | Viewing/editing one object's own arbitrary JSON metadata, bulk-editing the keys a multi-selection shares, and filling in a key that's missing from only part of one |
| **Scene Explorer** | Select · Isolate · Look At | A read/select tree over every object in the project, grouped the way the project itself groups them, for selecting, isolating (hiding everything else), or jumping the camera to look at whatever is clicked. Two optional filters narrow the tree: "Show only visible" (by Visibility) and "Filter by phase ratio" (a Min/Max range over Faces'/Polylines'/Model1Ds'/Model2Ds'/Solids' own Phase Ratio field, above)—both apply together when both are checked |

Every setting shown here is also reachable as a named command from the [command bar](#command-bar-scripting-and-exports)—the rollout panel and the command system are two views onto the same underlying settings. Properties → Modify Selected reaches the command bar through its own `Reassign <Field> <value>` form rather than a single fixed setting name, since it edits whichever objects are currently selected (see [Properties](#properties-editing-an-objects-own-typed-fields) above). The one true exception is Scene Explorer, which acts directly on the selection/scene rather than reading or writing a named setting at all. Properties → Defaults is a view over the menu bar's own existing Create/Modify commands rather than a setting of its own—it doesn't add any new command, only a place to review the last one's fields (see [Defaults](#properties-defaultsreviewing-the-last-create-or-modify-tool-you-used) above).

## Menu bar

If the settings rollout panel is a sprawling animal, the menu bar is the opposite kind of creature: a fast, lightweight bird perched along the very top of the screen. Click a parent tab and its children drop straight down—no resizing, no two-level hierarchy to manage, just a flat list one click away. It's grown to 24 parent tabs and well over 570 menu items in all, not counting the Layer tab, which rebuilds its own list live from whatever data layers the current project has loaded.

| Cluster | Parents | Covers |
|---|---|---|
| **App & history** | About · File · Edit | App info, project load/save, and global undo/redo, plus cloning the current selection |
| **Project setup & analysis** | Location · Setup · Layer · Analysis · Shade | Site/weather data sources, scene presets, data layers, analysis configuration, and stepping through simulated time |
| **Viewport** | View · Visibility | Camera navigation and standard views, and what's shown or hidden in the 3D scene |
| **Build → pick → edit** | Create · F(x,y) · Make · Select · Selection · Convert · Modify · Match · Transform · Delete | Creating objects—including parametric surfaces (`F(x,y)`) and tessellation, tiling, opening, and inset/extrude tools (`Make`)—selecting them (and seeing what's selected), converting between types, and modifying, matching, transforming, or deleting the selection |
| **Construction scheduling** | Schedule · `%` | The WBS/Activity/Calendar/Resource/Link model, its Gantt, critical-path, and 4D spatio-temporal clash-detection tools (see [Design, construction, and operation](#design-construction-and-operation)), plus one click to select—and see color-coded—every entity by schedule status: critical, delayed, completed, not started, in progress, or on hold |
| **Capture** | Capture | Screenshots, recordings, and chart/graph exports |
| **Guide** | Guide | The on-screen keyboard map (also opened with `?`) and mouse guide (also opened with `Ctrl+?`), with room for other reference material later |

Most items here call into the same named-action system behind the [command bar](#command-bar-scripting-and-exports), so a lot of what you can click in the menu bar you can also type.

## The SOLARCHVISION approach

**Solar-climatic vision means looking at architecture and urban space from the perspectives of the sun and climate.** Rather than treating sunlight as an unqualified benefit or relying only on a sun-path diagram, investigate where radiation reaches a surface or space, when it arrives, and whether its effect is desirable under local climatic conditions.

The approach treats solar design as an integrated problem spanning building form, orientation, the building skin, outdoor space, urban fabric, and renewable-energy systems. It considers both immediate design decisions and longer-term building performance across seasons and changing weather conditions.

The analysis is most useful when introduced early enough to influence fundamental choices—such as orientation, dimensions, layout, façade proportions, landscape placement, and shading—rather than being used only to check a nearly finished design.

The purpose is to help a project team identify promising options, recognize areas that may need further investigation, and exchange evidence in forms that support discussion among architects, landscape architects, urban planners, energy modelers, clients, municipalities, and other decision-makers.

### Active and passive strategies are complementary

- **Active solar strategy:** Shape and orient buildings and surfaces to make solar energy available for useful purposes. Depending on the project and systems, this may include solar collection or electricity generation.
- **Passive solar-climatic strategy:** Evaluate both beneficial and undesirable effects of solar radiation on buildings and outdoor spaces. Solar heat gains can help during cold periods but contribute to overheating during warm periods.

A design should not maximize solar exposure everywhere. It should balance useful gains and unwanted exposure while considering daylight, views, ventilation, construction, operation, and the needs of people using the space.

### From radiation to solar-climatic effect

The amount of solar radiation is not the same as its effect in a particular climate. The method described in the SOLARCHVISION publications includes the *Degree of Need to Shade/Shine*, which relates solar radiation to the difference between outdoor temperature and a desired indoor temperature. This provides a way to distinguish periods when solar radiation may be beneficial from periods when shading or other responses may be desirable.

### Analyze the whole design—not just one façade

1. **Building skin:** Study each orientation, transparent and opaque surfaces, overhangs, vertical and horizontal shading, and reflective elements.
2. **Building form and layout:** Compare orientation, proportions, massing, self-shading, and the relationship between transparent and opaque surfaces.
3. **Indoor and outdoor conditions:** Consider how solar exposure and shade may affect energy demand, daylight, comfort, and use of interior and exterior spaces.
4. **Outdoor space and urban fabric:** Examine how buildings, street orientation, spacing, trees, terrain, and secondary structures affect courtyards, sidewalks, plazas, and other public spaces.
5. **Renewable-energy systems and site planning:** Where relevant, consider solar collectors and other renewable-energy elements alongside building and landscape decisions; combine solar-climatic information with geographic and planning layers where supported.

### A practical solar-climatic design loop

1. **Establish the context.** Confirm location, orientation, topography where relevant, intended use, surrounding geometry, and the quality and coverage of available climate data.
2. **Choose meaningful periods and data types.** Consider representative climate patterns and relevant extremes. Where appropriate, compare long-term records, observations, and forecast scenarios.
3. **Check the solar inputs.** Confirm whether direct, diffuse, and global radiation values are supplied, estimated, interpolated, or post-processed. Note the time step and assumptions.
4. **Map performance and potential risks.** Review relevant surfaces and indoor or outdoor spaces across hours, days, and seasons. Look for both beneficial conditions and potential problems such as excessive exposure, persistent shade, overheating, or seasonal safety concerns.
5. **Generate alternatives.** Test changes to orientation, massing, transparent and opaque façade areas, shading devices, trees, landscape elements, and public-space layout where appropriate.
6. **Compare trade-offs.** Consider energy demand and production, comfort, daylight, health, safety, views, constructability, operation, and effects on neighboring spaces together.
7. **Communicate and refine.** Share views, graphs, and supported exports with the design team; repeat the analysis after design changes. Use specialist daylight, thermal, energy, wind, safety, or other simulation tools where required.

The method can inform early design, refinement of building or landscape elements, and review of existing places. It supports the identification of design questions and alternatives; it does not guarantee a universally optimal design or replace formal risk assessment or specialist calculations.

## Statistical scenarios, built from real data

A single weather or climate file can only show one version of the past or a forecast. SOLARCHVISION-BIM can instead work with a collection of ensemble members or climate scenarios and derive representative values from their distribution. The Case Bar exposes standard statistics—Minimum, Maximum, Average, and the 25th, 50th (median), and 75th percentiles—alongside three SOLARCHVISION-specific scenarios: **Leaning Low**, **Well-tempered**, and **Leaning High**.

<p align="center">
  <img src="test/image/baseline/study-layout1-median.png" width="700" alt="A full study layout—monthly building thumbnails, sun-path hemispheres, direct-normal-radiation and cloud-cover graphs—with hover tooltips reading out the full percentile breakdown for one data point, from Minimum through 25th/50th/75th Percentile, Leaning Low, Well-tempered, and Leaning High, up to Maximum">
</p>

<p align="center"><sub>Hovering any data point reads out its full statistic breakdown across the ensemble (<code>command/test/studies.svs</code>).</sub></p>

The implementation separates two related tasks:

1. **Calculate the target statistic from the full distribution.** The statistical routine sorts the available values for a time slot and calculates the requested statistic. Minimum and Maximum are the extremes; Average is the arithmetic mean; and the 25th, 50th, and 75th percentiles are order statistics selected from the sorted values (with the median averaging the two middle values when the sample count is even).
2. **Select real ensemble member(s) to represent that statistic in the simulation.** The scenario-selection workflow identifies the real ensemble member or members closest to the calculated target. Depending on the statistic and available members, it can use one, two, or three representative samples. Their hourly solar and impact values are then combined using the weighting rule appropriate to the selected statistic.

This means the displayed statistic and the weather member(s) used to drive a time-dependent simulation are related, but they are not the same operation. The simulation remains grounded in actual ensemble-member data rather than inventing a synthetic weather sequence independently of the source records.

### Percentiles and representative-member weighting

Minimum and Maximum use the single real member closest to the corresponding extreme. The 25th, 50th, and 75th percentiles each select up to two nearest members; the closest receives twice the weight of the second (**2:1**). This keeps the resulting hourly values closer to the requested percentile while using a second nearby member to reduce noise from relying on only one ensemble member.

<table align="center">
<tr>
<td width="50%">
  <img src="test/image/baseline/study-layout-1-median.png" width="100%" alt="A dual half-year sun-path diagram (June 21 to December 21, and December 21 to June 21), each hemisphere colored by direct solar effect in kWh degrees Celsius per square meter, median scenario">
  <p align="center"><sub>Direct solar <em>effect</em> across both half-years, median scenario (<code>study-layout-1-median</code>).</sub></p>
</td>
<td width="50%">
  <img src="test/image/baseline/study-layout-2-median.png" width="100%" alt="The same dual half-year sun-path diagram layout, this time colored by direct solar radiation in kWh per square meter instead of solar effect">
  <p align="center"><sub>The same layout, colored by direct solar <em>radiation</em> instead (<code>study-layout-2-median</code>).</sub></p>
</td>
</tr>
<tr>
<td width="50%">
  <img src="test/image/baseline/study-layout4-median.png" width="100%" alt="25th and 75th percentile sun-path rows stacked above two Surface Air Temperature graphs, one plain and one annotated with numeric values">
  <p align="center"><sub>25th/75th percentile rows stacked for direct comparison (<code>study-layout4-median</code>).</sub></p>
</td>
<td width="50%">
  <img src="test/image/baseline/study-pose-potential-active-median.png" width="100%" alt="75th, 50th, and 25th percentile sun-path rows stacked above a Direct Normal Radiation graph, for an active-strategy study">
  <p align="center"><sub>75th/50th/25th percentile rows for an active-strategy study (<code>study-pose-potential-active-median</code>).</sub></p>
</td>
</tr>
</table>

<p align="center"><sub>A few of the Case Bar's other layout options, all driven from the same underlying statistics (<code>command/test/studies.svs</code>).</sub></p>

The implementation also handles missing or filtered data at the hourly level. A sample contributes only when the required values are defined and it passes the applicable member filter. If a sample cannot contribute for a particular hour, its weight is not reassigned to another sample. If no selected sample has usable data, the result remains undefined rather than silently treating missing data as zero.

### The full set of analysis layouts

The images above are a few of the Case Bar's layout options; the full picker (`Plot Layout Index`, numbered `-2` through `8`, plus `-4`, `-3`, and `9`, each reachable from the Setup menu as its own individually named action rather than through the numbered spinner) has 14 presets in total. Each rearranges the same underlying analysis graph around a different question—energy vs. effect, one data layer vs. several, one sky scenario vs. all four—without changing which statistic or ensemble member is behind the numbers.

| # | Name | What it shows |
|---|------|----------------|
| `-4` | Full-Space Schedule Plot | The project Gantt/WBS board alone, given this whole pane rather than sharing it with any weather plot—useful once the WBS has enough steps that `-3`'s smaller budget starts compressing rows. |
| `-3` | Schedule & Climate/Weather Plots | Jumps straight to the project schedule/Gantt layout from wherever the analysis graph currently is. |
| `-2` / `-1` | Direct Solar Energy / Effects Along Sun-Path Cycles | The annual active/passive solar-cycle diagram, YC-book style, across both half-years. |
| `0` | Default Hourly and Daily Climate/Weather Plots | One impact diagram plus an hourly plot of whichever data layer is currently selected. |
| `1` / `2` | Solar Energy- / Effects-Based Hourly and Daily Climate/Weather Plots | Direct radiation and cloud cover, or direct effect and dry-bulb temperature. |
| `3` | Wind-Based Hourly and Daily Climate/Weather Plots | Wind-impact diagrams plus hourly dry-bulb temperature and wind speed. |
| `4` | Probabilistic Hourly and Daily Temperature Plots | Dry-bulb temperature, one statistical-ranges/normal-lines view and one raw-data/probabilities view. |
| `5` / `6` | Scenario-Based Hourly Climate/Weather Temperature / Wind Speed Patterns | The same data layer (temperature or wind speed), plotted once per sky scenario across all four. |
| `7` | Various Hourly Climate/Weather Element Patterns | Pressure, wind speed, relative humidity, and dry-bulb temperature. |
| `8` | Hourly and Daily Direct and Diffuse Solar Patterns | Global passive impact and sun-path diagrams, plus hourly direct and diffuse horizontal radiation. |
| `9` | Sonification Piano-Roll and Hourly Climate/Weather Plots | A vertical C0–C8 piano-roll panel above the hourly plot of whichever data layer is currently selected—see [Sonification](#sonification-turning-weather-into-a-melody) below. |

<table align="center">
<tr>
<td width="33%">
  <img src="test/image/baseline/study-pose-potential-passive-median.png" width="100%" alt="The default layout: one impact diagram plus an hourly plot of the currently selected data layer, median scenario">
  <p align="center"><sub>The default layout (<code>study-pose-potential-passive-median</code>).</sub></p>
</td>
<td width="33%">
  <img src="test/image/baseline/study-layout3-median.png" width="100%" alt="Wind-impact diagrams plus hourly dry-bulb temperature and wind speed graphs, median scenario">
  <p align="center"><sub>Wind-based layout (<code>study-layout3-median</code>).</sub></p>
</td>
<td width="33%">
  <img src="test/image/baseline/study-layout5-median.png" width="100%" alt="Hourly dry-bulb temperature plotted once for each of the four sky scenarios, median scenario">
  <p align="center"><sub>Temperature across all four sky scenarios (<code>study-layout5-median</code>).</sub></p>
</td>
</tr>
<tr>
<td width="33%">
  <img src="test/image/baseline/study-layout6-median.png" width="100%" alt="Hourly wind speed plotted once for each of the four sky scenarios, median scenario">
  <p align="center"><sub>Wind speed across all four sky scenarios (<code>study-layout6-median</code>).</sub></p>
</td>
<td width="33%">
  <img src="test/image/baseline/study-layout7-median.png" width="100%" alt="Pressure, wind speed, relative humidity, and dry-bulb temperature plotted together, median scenario">
  <p align="center"><sub>Pressure, wind, humidity, and temperature together (<code>study-layout7-median</code>).</sub></p>
</td>
<td width="33%">
  <img src="test/image/baseline/study-layout8-median.png" width="100%" alt="A global passive-impact diagram and sun-path diagram, plus hourly direct and diffuse horizontal radiation graphs, median scenario">
  <p align="center"><sub>Solar overview: impact, sun-path, and direct/diffuse radiation (<code>study-layout8-median</code>).</sub></p>
</td>
</tr>
</table>

<p align="center"><sub>Layouts <code>-2</code>, <code>-1</code>, <code>2</code>, and <code>4</code> are pictured earlier above; <code>-3</code> and <code>-4</code> (the project schedule, combined or Gantt-only) swap the whole panel for a Gantt chart instead and aren't pictured here (<code>command/test/studies.svs</code>).</sub></p>

### Leaning Low, Well-tempered, and Leaning High: scenarios unique to SOLARCHVISION

These three options are **not percentiles**. They are rank-weighted means—statistical estimators that use every defined value in the sorted distribution, with a weight determined by its rank:

- **Leaning Low:** weights lower-ranked values more strongly, with weights decreasing toward the high end. It produces a value between the mean and the minimum.
- **Well-tempered:** uses a triangular weighting that peaks at the center rank and decreases toward both extremes. Every value contributes, but central values have more influence. The name refers to J.S. Bach's *Well-Tempered Clavier*: “well-tempered,” not “even-tempered,” because the weighting is deliberately non-uniform while remaining balanced around the center.
- **Leaning High:** weights higher-ranked values more strongly, with weights increasing toward the high end. It produces a value between the mean and the maximum.

Unlike a percentile, which reads a value at one position in the sorted distribution, each of these three estimators is influenced by the entire distribution. The resulting target is then matched to one or more real ensemble members for the time-dependent simulation.

For Average and the three SOLARCHVISION rank-weighted scenarios, up to three nearest representative members are selected and their usable hourly samples are combined with **equal weights**. These statistics describe the distribution as a whole rather than a single rank, so equal weighting helps reduce single-member noise without biasing the result toward one selected member. The number of members is therefore statistic-specific: one for Minimum/Maximum, two for the three percentiles, and three for Average and the SOLARCHVISION scenarios. For passive-impact studies, directional statistics are remapped during member selection so that high/low scenario labels remain intuitive for the passive-impact interpretation.

<p align="center">
  <img src="test/image/baseline/study-layout2-median.png" width="700" alt="A Case Bar layout titled Analysis of Passive Potentials, with a cross-section skyline thumbnail strip, sun-path hemispheres, a Direct Normal Effect graph, and a Surface Air Temperature graph below it, median scenario">
</p>

<p align="center"><sub>The Case Bar's "Analysis of Passive Potentials" layout, for a passive-impact study (<code>command/test/studies.svs</code>).</sub></p>

The implementation is documented in the source files [`normal.pde`](src/solarchvision_bim/normal.pde), which calculates the nine representative statistics, and [`averagedScenarioValues.pde`](src/solarchvision_bim/averagedScenarioValues.pde), which combines hourly values from the selected representative members. The scenario-selection logic is also handled by the related `findScenarioCloseToDailyStatistic` workflow.

### Sonification: turning weather into a melody

The same five reference statistics from the section above—Min, Leaning Low, Well-tempered, Leaning High, and Max—can also be *heard*. In the two melodic modes, each hour (or, for a climate-archive/typical-year window, each division) is swept once through those five values in order, Min up to Max and back down to just short of Min again, dividing the hour into eight equal steps: `Min, Leaning Low, Well-tempered, Leaning High, Max, Leaning High, Well-tempered, Leaning Low`—then the next hour's own five values play the same eight-step shape. The whole span (`STUDY.startDay`..`STUDY.endDay`) sonifies this way, one single melodic line, so a season's rise and fall in temperature—or wind, or radiation, or whichever data layer is currently selected—comes through as a contour you can follow by ear.

This is sonification, not composition: the pitch a given value gets is computed directly from where it sits in its own range (one shared C0–C8 scale in Absolute mode, a fixed octave lane in Normalized), never chosen for melodic or harmonic effect, so the whole point is to let an hour's spread or a season's drift come through as something audibly tight or wide, hot or cold—not to express anything beyond the data itself. A few choices do lean toward making the result pleasant to listen to and easy to notate rather than purely diagnostic—the deliberately simple, accidental-light C-major spelling below, the "Well-Tempered" naming and its Bach reference, the up-and-back-down melodic shape itself, Overlaid/Overlapped's layering of two readings as a texture rather than a second export—but none of those touch the actual value-to-pitch mapping, which stays strict and reversible throughout.

Seven modes are available, picked per export, and cyclable on the piano-roll panel itself via **Next/Previous Sonification Visualization Mode** (Ctrl+Right/Left, or from the command line/scripts—neither has a menu row of its own, but re-selecting **Layout 9** below while already on it calls the forward one). The cycle groups the four swept-melody modes first, then the three simultaneous-block-chord modes:

- **Absolute:** every value is mapped onto one shared C0–C8 scale, anchored to the current layer's own chart-axis bounds. An hour whose five values huddle close together actually *sounds* huddled—a tight cluster of nearby pitches—rather than always being stretched across the same fixed span regardless of how close the real values are.
- **Normalized:** each of the five statistics instead always sits in its own fixed octave lane (C2–C6), positioned within that lane by rescaling it against that hour's own min and max (the same hour, not a fixed/global range). Every hour has the same registral shape; only the fine pitch within each lane moves.
- **Overlaid:** Absolute's and Normalized's own eight-step melodies, both at once—every step sounds that step's shared-scale pitch (Absolute's reading) and its own-lane pitch (Normalized's reading) together, rather than having to re-export or re-watch the panel twice to compare the two. On the piano roll the Absolute voice keeps its usual filled dot/solid line; the Normalized voice sits right alongside it as a hollow ring with a thinner line, both still colored by the same reference statistic.
- **Overlapped:** Overlaid's own two-readings-at-once idea, but swept across a shorter, four-step shape built only from the same three *middle* statistics Chord uses (Leaning Low, Well-tempered, Leaning High)—Min and Max left out for the same reason Chord leaves them out. The shape itself is deliberately lopsided: Leaning Low → Well-tempered → Leaning High → Well-tempered, ending on Well-tempered rather than looping all the way back down to Leaning Low the way every other mode's sweep does. Drawn with the same filled-dot/hollow-ring pairing as Overlaid, just narrower and visibly asymmetric on the piano roll.
- **Chord:** only the three *middle* statistics—Leaning Low, Well-tempered, Leaning High—sounded together as one simultaneous chord per hour rather than swept in sequence, using the same fixed-octave-lane placement as Normalized. Min and Max are left out: Normalized's own per-lane placement already pins those two to a fixed floor/floor-plus-an-octave wherever the data moves, so a chord built from them would add nothing Normalized's own melody doesn't already show.
- **Chord3:** Chord's own three middle statistics and simultaneous-chord timing, but placed on Absolute's shared C0–C8 scale instead of Normalized's fixed per-lane octaves—a direct side-by-side comparison of the two pitch-mapping options on the same three notes. Unlike Chord, which stays within a roughly fixed registral window all year, Chord3's chord as a whole rides up and down with the season, since the shared scale tracks the data the same way Absolute's melody does.
- **Chord5:** the same shared-scale chord idea as Chord3, but over all five reference statistics (Min through Max) rather than just the three middle ones. Leaving Min/Max out only made sense for the fixed-lane mapping Chord/Normalized use (which would just pin them to a fixed floor/floor-plus-an-octave); on the shared scale, Min and Max land wherever the data actually puts them, same as every other note, so including them adds real information instead of a redundant one.

**Layout 9** ("Sonification Piano-Roll and Hourly Climate/Weather Plots", table above) shows this visually: a vertical C0–C8 piano keyboard alongside a piano-roll rendering of the exact same melody or chord the MIDI export below would write, directly above the usual hourly plot of whichever layer is selected—so the roll and the chart underneath it are always reading the same data.

<table align="center">
<tr>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_absolute.png" width="100%" alt="Layout 9's piano-roll panel in absolute mode: a vertical C0-C8 keyboard with a melodic contour tracing a year's worth of temperature data on one shared scale">
  <p align="center"><sub>Absolute mode (<code>sonification_piano_roll_absolute</code>).</sub></p>
</td>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_normalized.png" width="100%" alt="The same panel in normalized mode: each of the five reference statistics confined to its own fixed octave lane, hour by hour">
  <p align="center"><sub>Normalized mode (<code>sonification_piano_roll_normalized</code>).</sub></p>
</td>
</tr>
<tr>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_overlaid.png" width="100%" alt="The same panel in overlaid mode: the absolute and normalized melodies drawn together, a filled dot and line for the absolute reading and a hollow ring and thinner line for the normalized reading at every step">
  <p align="center"><sub>Overlaid mode (<code>sonification_piano_roll_overlaid</code>).</sub></p>
</td>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_overlapped.png" width="100%" alt="The same panel in overlapped mode: the same filled-dot and hollow-ring pairing as overlaid, but swept across a narrower, asymmetric four-step shape built only from the three middle reference statistics">
  <p align="center"><sub>Overlapped mode (<code>sonification_piano_roll_overlapped</code>).</sub></p>
</td>
</tr>
<tr>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_chord.png" width="100%" alt="The same panel in chord mode: just the three middle reference statistics, stacked at a single x position each hour instead of swept, forming a row of vertical posts">
  <p align="center"><sub>Chord mode (<code>sonification_piano_roll_chord</code>).</sub></p>
</td>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_chord3.png" width="100%" alt="The same panel in chord3 mode: the same three middle reference statistics as chord mode, but placed on the shared scale instead of fixed per-lane octaves, so the whole chord rides up and down with the season">
  <p align="center"><sub>Chord3 mode (<code>sonification_piano_roll_chord3</code>).</sub></p>
</td>
</tr>
<tr>
<td width="50%">
  <img src="test/image/baseline/sonification_piano_roll_chord5.png" width="100%" alt="The same panel in chord5 mode: the same shared-scale chord idea as chord3, but over all five reference statistics including Min and Max">
  <p align="center"><sub>Chord5 mode (<code>sonification_piano_roll_chord5</code>).</sub></p>
</td>
<td width="50%"></td>
</tr>
</table>

<p align="center"><sub>Layout 9, enlarged, for a full typical-year window (<code>command/test/sonification_piano_roll.svs</code>).</sub></p>

**Export Sonification > Well-Tempered Variations** (Setup menu, right below Layout 9) writes seven Standard MIDI Files, seven MusicXML scores, *and* seven PNGs of the current layer to the project's export folder in one action—one trio of files per mode. The `.mid` files are playable in any MIDI-capable player or soundfont synthesizer; the `.musicxml` files open in any notation program (MuseScore, Finale, Dorico, …) as real engraved sheet music; the `.png` for each mode is a snapshot of Layout 9's own piano-roll/hourly-chart panel in that mode, captured automatically during the export and referenced from that mode's own score as a title-page header image—so the printed score carries a picture of the very data it was built from. The name is not a coincidence: "Well-tempered" (the section above) already takes its name from J.S. Bach's *The Well-Tempered Clavier*, and the sonification feature leans into the same reference a second time. Book 1's own opening piece, the **Prelude in C major, BWV 846**, is built from a single unbroken arpeggiated figure swept up and back down across each chord in turn, bar after bar—the same up-then-back-down shape the Absolute/Normalized eight-step melody (and Overlaid's own doubled version of it, or Overlapped's own shorter, lopsided version of it) traces across each hour's reference statistics, just in weather instead of harmony.

The `.mid`/`.musicxml` pair represents the exact same note sequence at two different notated speeds, not two different pieces: the `.mid` files pace the feature's own sweep (8 steps per quarter note for Absolute/Normalized/Overlaid, 4 for Overlapped) for playback, while the `.musicxml` scores re-pace each one to fill a full 4/4 measure per column purely for legibility—8 eighth notes for Absolute/Normalized/Overlaid, 4 quarter notes (one per beat) for Overlapped—a year of hourly `.mid` data would otherwise print as an unreadable, unbroken run of 32nd notes. Chord/Chord3/Chord5's own single simultaneous event becomes a whole-note chord filling its own measure the same way. Every score stays in plain C major with no key signature and no per-export key detection—every black key is always spelled as a flat (Db/Eb/Gb/Ab/Bb), never a sharp. Overlaid's and Overlapped's own two pitch-mapping readings each become two independent MusicXML voices in the same measure, matching how the piano-roll panel above already draws them as two separate lines rather than as block chords.

All three files' own names carry a `_from_<first day>` stamp (e.g. `_from_January 15`) so the actual calendar date a file starts on is visible without reopening the project to check it against the index-based `_days0-12` tag next to it—Climate Archive/Typical Year/Engineering exports (not tied to any one real year) get just "Month Day"; Ensemble Observation/NAEFS Forecast exports (which *are* a specific real year's data) get the year appended too. Capturing the PNG means briefly switching the view to Display All Viewports and cycling Layout 9 through all seven modes during the export itself, same as cycling through them by hand on the piano-roll panel above—if that capture fails for any reason, the affected mode's score is still written, just without a header image.

A GitHub Actions workflow (`.github/scripts/render_sonification_video.py`) can turn one mode's own `.mid`/`.musicxml`/`.png` trio into a single finished, social-media-ready vertical video—audio rendered from the `.mid` through a soundfont, the score's pages turned in sync with it, and the `.png` header animated as a scrolling chart with a playhead tracking the current note—captioned with the score's own title and credit line:

<p align="center">
  <img src="docs/images/sonification_rendered_example.png" width="700" alt="A single frame from a rendered sonification video: a scrolling Surface Air Temperature chart with a green playhead, the title 'Toronto Surface Air Temperature Climate Patterns' and composer credit, and the animated score beneath it with a red cursor on the currently sounding chord">
</p>

<p align="center"><sub>One frame from a rendered Chord mode export, posted as an Instagram Reel—not a reproducible test baseline like the panels above, just an example of what the finished pipeline actually produces.</sub></p>

The implementation is documented in the source files [`sonification.pde`](src/solarchvision_bim/sonification.pde) (the pitch-mapping math), [`exportSonificationMidi.pde`](src/solarchvision_bim/exportSonificationMidi.pde) (the MIDI file writer), and [`exportSonificationMusicXML.pde`](src/solarchvision_bim/exportSonificationMusicXML.pde) (the MusicXML score writer and the header-image logic); [`viewport2D.pde`](src/solarchvision_bim/viewport2D.pde)'s `plotMusicSheet()` draws Layout 9's own piano-roll panel.

## Method and publications

SOLARCHVISION-BIM is the product of the author's own research into solar-climatic design, carried on for decades and implemented by hand—connecting weather data, building geometry, and environmental analysis into one tool, one design question at a time. The publications below mark some of that work's milestones, not where it started or where it stops.

The following publications describe the principles behind SOLARCHVISION's solar-climatic approach and show how weather data, solar orientation, building geometry, and urban context can inform design decisions.

- Samimi, Mojtaba. *From the Sun to the Architect (AZ MEHR TA MEHRAZ): Calculation of General Patterns of Direct and Diffuse Solar Radiation for 16 Cities of Iran, Analysis of the Sun’s Positive and Negative Effects on Different Building Orientations and Inclinations and Design Optimization using the Perspectives from the Sun*. M.Arch thesis (Supervisor: M. Tahbaz), Faculty of Architecture and Urban Planning, Shahid Beheshti University, Tehran, 2002–2007, completed 2007 *(recipient of two national awards)*.
- Samimi, Mojtaba, and Farshad Nasrollahi. [*Intelligent Design using Solar-Climatic Vision: Energy and Comfort Improvement in Architecture and Urban Planning using SOLARCHVISION*](https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8). Young Cities Research Paper Series, Volume 09, 2014.
- Samimi, Mojtaba. [“Weather Data and Solar Orientations.”](https://doi.org/10.1007/978-3-319-15030-7_12) In *Future City: Architecture for Optimal Living*, edited by Stamatina Th. Rassia and Panos M. Pardalos, Springer, 2015, pp. 221–240.
- [SOLARCHVISION presentation at Ouranos](https://www.dropbox.com/scl/fo/5r66ns7r9j0rezprwa567/ADuKLQ_qQo98gDnlqDQMXVY?dl=0&e=2&preview=SOLARCHVISION_2015_12_09_Ouranos.pdf&rlkey=0x1wzfy5dll3bvx6j9ltw96v6)
- [BIM6D presentation](https://www.dropbox.com/scl/fi/vyfqllzj7hnb3rhvpnwus/BatimentDurable_MojtibaSamimi_20171123.pdf?rlkey=lzpoqyu59vp8wb4qidqtradaw&e=1)

If you build upon, adapt, or reimplement these methods in academic research or software tools, **please acknowledge prior art**—especially when foundational concepts trace back to the same academic lineage!

For an acceptable example of how published solar-climatic methods could be independently reimplemented and properly credited, see [IFC Viewer Online](https://ifcvieweronline.eu) ([SOLARCHVISION's passive shade/shine impact on the IFC](https://github.com/j03rul4nd/ifc-viewer-online/pull/241)), which reimplemented SOLARCHVISION's passive and active solar-climatic impact analysis (*Degree of Need to Shade/Shine*) directly on IFC models in the browser with explicit attribution in both code and interface.

## Related projects

SOLARCHVISION-BIM is one of a small family of related tools from the same author. The most relevant today:

- **[grib2_solarchvision](https://github.com/archmoj/grib2_solarchvision)** — a sibling application, also started in Processing and later ported to a standalone Java/Gradle build to work with GRIB2's own native decoding dependencies. It's a beast in its own right: it downloads and decodes raw gridded weather and ensemble-forecast data—eleven domains today, directly from Environment Canada, NOAA, and ECMWF, at each model's own full grid resolution rather than a single pre-digested bulletin station. See [`vendor/grib2_solarchvision`'s own README](vendor/grib2_solarchvision/README.md#supported-forecast-models) for what each domain actually is—operating center, resolution, run cadence, ensemble size where relevant—and a few of its own operational quirks.

  This project's own scheduled CI pipeline (`xml-export.yml`, here, not in the vendored repo) renders a subset of those eleven—nine domains today (HRRR, HRDPS, GDPS, RDPS, GEPS, REPS, GFS, RRFS, IFS), each out to its own real forecast reach (10 to 16 days for the global domains, 2 to 3.5 days for the regional ones)—daily. GEFS and REFS (RRFS's ensemble companion) are both decoded by `grib2_solarchvision` already but deliberately left out of this particular pipeline for now—GEFS because it's currently a single-member decode rather than the full ensemble, REFS because its own four separate regional domains (CONUS/AK/HI/PR) would roughly double this pipeline's own job count on their own. Either can be added the same way RRFS/IFS just were, if and when it's worth that cost.

  That daily pipeline runs as 216 independent jobs in parallel, one per domain/forecast-hour chunk, against three government operating centres' own servers—at that scale, an isolated timeout on an otherwise healthy day is the expected failure shape, not the exception, the same way a handful of rays miss their mark in any large parallel render. `.github/workflows/xml-export.yml`'s own `collect-all-models` job now handles that the same way [render viewport](#render-viewport-pixel-exact-camera-rendering)'s own second pass handles a dropped pixel: reconcile what actually came back against `.github/scripts/xml_export_matrix.json`—the one authoritative list of what should exist, not a guess inferred from whatever samples happen to have survived—re-run only the chunks that are genuinely missing, and fold them into the same merge rather than leaving that day's output permanently short. Not every gap gets retried the same way, though: a domain that's lost most of its own chunks (80% missing, say) almost always means its source is briefly unavailable, not that a run of bad luck hit several unrelated jobs at once, and retrying straight into a real outage just burns CI minutes timing out a second time—so that threshold is evaluated per domain, and a domain past it is left alone and logged rather than retried. The one thing none of this papers over is a day where nothing came back at all; that still fails loudly, the same as before this existed.

  Plugging this project's own ensemble-forecast features into that richer source took more than pointing at an XML file. Three government operating centres publish this data under three unrelated retrieval conventions, each with its own per-domain naming and level quirks for the identical physical quantity, and several fields are genuinely absent at forecast hour 0 for physical reasons rather than as an error—a missing-by-physics file and a missing-by-bug file look identical from the outside unless the code checking for one already knows the difference. None of that reaches this project: by the time `Use Collection of Forecasts <filename>` loads one of grib2_solarchvision's own exported XML files, every one of those upstream differences has already been reconciled into a single per-location file, on a predictable schedule, without over-fetching from the producers or over-allocating memory for data a given domain will never actually produce. Scattered, free, publicly documented forecast data and one ready-to-use file at this project's own coordinates are two very different things to build—closing that gap is most of what `vendor/grib2_solarchvision` actually does, and the reason it's engineered as its own project rather than a thin download script.

  A phase-1 integration now lets this project's own ensemble-forecast features (see [Weather, climate, and geographic data](#weather-climate-and-geographic-data)) draw on that richer, multi-model, grid-sampled data directly at the project's own coordinates and its immediate neighborhood, pooling several models into one forecast picture instead of relying on a single nearest NAEFS bulletin station as today—this is not a replacement for NAEFS, which stays exactly as it is, but a second source feeding the same underlying array alongside it.

  `grib2_solarchvision` samples any point directly on a model's own native grid rather than a fixed bulletin station—a global domain (GDPS, GEPS, GFS, IFS) can be queried anywhere on the planet, and its regional, high-resolution domains (HRDPS, HRRR, REPS, RDPS, RRFS) bring forecast detail down to a scale NAEFS's global-ensemble-only design can never reach. The forecast time step and which model run to use are independently selectable per domain too, rather than one fixed cadence—down to a 1-hour step where a domain's own data supports it (HRDPS, HRRR, RRFS), and automatically switching step partway through the window for the two domains whose own live data does the same (GEPS, GFS).

  The new `Use Collection of Forecasts <filename>` menu/command option (see [command/README.md](command/README.md)) loads one of `grib2_solarchvision`'s own exported XML files and merges it into the same underlying ensemble-forecast data array `Use NAEFS Forecast` already populates, so every analysis and scheduling feature already built around NAEFS data keeps working unchanged (full design in [GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md](GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md#phase-1-integration-with-solarchvision_bim)). Phase 1 is deliberately narrow: only the nearest-grid-point sample (ring0, no ring1/ring2 uncertainty data yet) for 3 fixed stations reusing NAEFS's own Toronto/Montreal/Vancouver coordinates, and 6 variables with a clean match to an existing data layer (temperature, relative humidity, wind direction and speed, total precipitation, and total cloud cover—cloud cover converted from the export's own "%" to that layer's "tenth" unit, the same convention NAEFS's own feed uses)—pressure still has more than one plausible match today and is deliberately left unwired rather than guessed at (see [GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md](GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md#phase-1-integration-with-solarchvision_bim) for why cloud cover's own three ids turned out not to be ambiguous after all). Beyond phase 1, domain coverage is expected to grow further (GEFS and ECMWF's IFS directly, and a longer forecast window on the long-range domains to match NAEFS's own 16-day reach), and new variables relevant to building and site-planning work are planned—visibility, and precipitation-type distinctions such as freezing rain—beyond the temperature, wind, pressure, cloud cover and precipitation set it exports today.

  [`vendor/grib2_solarchvision/`](vendor/grib2_solarchvision/) is a git submodule pointing at [`archmoj/grib2_solarchvision`](https://github.com/archmoj/grib2_solarchvision)'s own standalone repository, pinned to one commit rather than a copied tree, so both sides share a single real history instead of two that can quietly drift apart. It keeps its own independent Gradle build there rather than becoming part of this project's own Processing build. A plain `git clone` of this repo leaves that directory empty—clone with `--recurse-submodules`, or run `git submodule update --init` afterward, before building anything that touches it; every CI job that does (`xml-export.yml`, `xml-export-debug.yml`) checks it out automatically via `actions/checkout`'s `submodules: true`.

## Technical overview

### Modeling and visualization

The application includes a 3D geometry system for points, faces, solids, groups, polylines, materials, and 1D/2D models. Supported workflows include object creation, selection, transformation, grouping, visibility, layers, and material assignment. Procedural vegetation and parametric objects can represent aspects of the built and natural environment.

Import workflows support IFC, gbXML, OBJ, DAE, DXF, GLB, PLY, LAS, and STL files. The exact geometry and information retained depend on the format and source file. LAS point clouds can be meshed into surfaces during import, with options available through the import dialog.

The interface provides 3D, world/geographic, and study/time views. Rendering supports perspective and orthographic cameras, surface and edge display, analytical overlays, and cached or clipped rendering for interactive performance. The night sky renders a Milky Way photo texture with real diurnal rotation and galactic-plane tilt, plus Mercury through Saturn individually positioned and independently toggleable. Dedicated SOLARCHVISION render actions combine pre-bake and post-processing for the current viewport or all sections. Calibrated solar/shading workflows operate at global orientation/inclination, vertex, pixel (camera-render), and section levels. Separate undo/redo histories support the 3D scene, 3D viewport, geographic station state, and 2D study graph.

### Solar, shade, and environmental analysis

Solar workflows use the project location and time, weather or climate radiation data, and modeled geometry. Supported calculations and visualizations include solar direction, direct and diffuse radiation handling, shadow/occlusion calculations, and solar impact at global orientation/inclination, vertex, pixel (camera-render), and section levels. These shading methods are calibrated to agree across their respective representations. Other environmental features may include wind visualization, wind-rose views, environmental impact fields, contours, raster-like representations, and atmospheric/cloud visualization.

Exact outputs depend on the selected study and available data.

### Weather, climate, and scenario data

Supported workflows include EPW/TMY, CWEEDS, CLMREC, ensemble forecast and observation data, and meteorological station data. Loading, processing, and analysis workflows prepare source data for variables and visual layers. Ensemble and multi-year data can be explored across hours, days, scenarios, and years, with statistical summaries and percentile-based views where supported.

### Geographic context and time

The geographic subsystem supports latitude/longitude positioning, map projections, map tiles, station locations, zoom levels, and terrain visualization. The Earth model can display map imagery around the project location with geographic-grid and terrain context. Companion import scripts can generate contextual building massing from OpenStreetMap and Overture Maps data. Time-dependent studies can be explored by hour, day, season, annual period, forecast period, or scenario, depending on the dataset.

### Projects, commands, and exchange

Project persistence uses structured XML for supported model geometry, layers, materials, station information, time state, study configuration, analysis settings, object properties, pinned hover points, and the study graph's zoom/pan view. The command system supports interactive entry and scripts or text files for repeatable operations.

Export options include OBJ, time-series/date-series OBJ, LAS, RAD, SCR, HTML, and viewport image capture. OBJ export includes polylines as `l` (line) elements alongside faces. The import and export capabilities are described in the [command reference](command/README.md).

A typical supported workflow is:

```text
BIM / CAD / Mesh / Point-Cloud Model
                  +
       Geographic Location / Site
                  ↓
          Weather / Climate Data
                  ↓
        Select Time and Scenarios
                  ↓
     Solar / Shade / Environmental Study
                  ↓
      Explore 3D Views and Study Graphs
                  ↓
             Save or Export
```

For exact commands and additional workflows, consult the [command reference](command/README.md) and [import documentation](import/README.md).

## Built with the same care throughout

The same habit of thinking something through and writing the reasoning
down, not just the result, shows up across every layer of this
project, not only in one corner of it:

- **The test scenarios** (`command/test/*.svs`) aren't minimal
  fixtures. `tower_green_schedule.svs` builds a 5-level green tower —
  a parametric hyperboloid facade, a helicoid spiral stair, a saddle
  roof carrying solar panels and a rainwater cistern — tied to a
  9-activity 4D schedule with critical-path computation, with the
  script's own comments explaining why each modeling and scheduling
  choice was made at that scale.
- **`vendor/grib2_solarchvision`'s own CI pipeline** treats an
  isolated timeout against a live government data feed as the
  expected shape of failure, not an incident: it reconciles actual
  output against the one authoritative matrix of what should exist,
  repairs only genuine gaps, and knows the difference between "a few
  chunks timed out" and "this domain's source is down" (an
  80%-missing domain is left alone and logged, not retried into a
  real outage). Its own domain forecast-hour ranges were verified
  directly against MSC Datamart and NOAA's NOMADS, not assumed from a
  table that had quietly gone stale.
- **The exported XML files** describe their own units and conventions
  in the file itself — compass bearings, neighborhood-ring meanings —
  so a consumer never has to go find a README to interpret a number
  correctly.

None of this is exhaustive — it's the same instinct recurring, not a
list of every place it shows up.

## Contribute and follow the project

SOLARCHVISION-BIM is open source. If it is useful to your work:

- **Star the repository** to help others discover it.
- **Follow the project** for updates.
- **Try it and report issues** through the [GitHub repository](https://github.com/archmoj/solarchvision_bim).
- **Explore the code and contribute** improvements, documentation, or bug reports.

When reporting an issue, include your operating system, the steps to reproduce the problem, the relevant dataset or workflow, and any error message that may help diagnose it.

See [CONTRIBUTING.md](CONTRIBUTING.md) for installing Processing, running the application from source, running the test suite, and building a distributable.

## License

The source code and documentation are released under the [GNU General Public License v2](LICENSE.md). Bundled third-party libraries (in `dist/lib/`, once built), the bundled font and imagery, and the external weather/elevation/imagery data sources used at runtime all carry their own separate terms—see [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md). See [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md) for acknowledgements and thanks.

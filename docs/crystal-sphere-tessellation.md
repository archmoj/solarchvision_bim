# Crystal-sphere tessellation: a quad-based icosahedral sphere

This is a `solarchvision_bim`-side doc: it covers the sphere-modeling
architecture in `src/solarchvision_bim/create3D.pde`
(`add_CrystalSphere`, `add_SuperSphere`, `createLozenge`), used for
the sky dome and diffuse-radiation sampling
(`src/solarchvision_bim/buildSkySphere.pde`,
`src/solarchvision_bim/sky3D.pde`).

The common "icosphere" approach recursively bisects an icosahedron's
20 triangular faces. `add_CrystalSphere` instead tiles the same
12-vertex icosahedron with **10 quads (rhombi)** — each rhombus a pair
of adjacent icosahedron triangles — and subdivides those quads
recursively instead of triangles.

## Why quads

- **A natural per-patch (u, v) parameterization.** A rhombus has an
  intrinsic 2D coordinate system a triangle doesn't; `sky3D.pde` uses
  it directly for texture-mapping the star/sky imagery. A triangle
  geodesic sphere has no equivalent without extra per-triangle
  chart-stitching, and a lat-long UV-sphere gets it for free but pays
  with two degenerate poles.
- **No polar singularity.** The lat-long sphere collapses an entire
  ring of faces to a point at each pole — awkward for sampling and
  for radiance code in particular. The icosahedral-quad base instead
  spreads its 12 irregular (5-valent) vertices evenly across the
  whole sphere, with none of the "infinitely thin wedge" degeneracy a
  pole creates.
- **Simpler subdivision bookkeeping.** `createLozenge`'s quad
  midpoint/reflection logic doesn't need the "upward vs. downward
  triangle" orientation cases a Class I/II/III triangle geodesic
  subdivision scheme requires.
- **Structured, grid-like indexing per patch.** Each rhombus
  subdivides into what's effectively an n×n quad grid — friendlier to
  cache-coherent layout and per-patch structured-grid logic than a
  triangle mesh's more irregular adjacency.
- **A two-tier LOD split in practice.** `add_CrystalSphere` only
  re-runs when the topology itself needs to change; everywhere
  resolution needs to vary cheaply and often (sky-dome display detail,
  per-surface diffuse-sampling density), the code instead calls the
  independent, much lighter `funcs.getSubFace` (`functions.pde`) on
  individual faces, with no global rebuild or welding involved.

One honest caveat: quads alone don't fix cell-area uniformity the way
a triangle geodesic sphere's known distortion might suggest they
would — the radial-projection mechanism that causes that distortion
applies equally to quads. The benefits above are real; perfect
cell uniformity isn't one of them without further work (e.g. a
relaxation pass).

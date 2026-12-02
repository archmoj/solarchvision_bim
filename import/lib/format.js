"use strict";
/**
 * lib/format.js
 *
 * Ground rectangle (Mesh2 line) + more_info.svs writer. Data-source-
 * agnostic (trees array may be empty), mirroring
 * solarch_3d_common.py's write_more_info_svs.
 */

const fs = require("fs");

/** Mirror Python's default `str(float)` formatting for the header comment
 * (e.g. 200 -> "200.0", 45.4992 -> "45.4992"), so more_info.svs's header
 * line matches the Python implementation's output exactly for the same
 * --lat/--lon/--radius input. */
function formatPyFloatLike(v) {
  return Number.isInteger(v) ? `${v}.0` : String(v);
}

/** Format a coordinate as a plain integer when it's a whole number (e.g.
 * -250, matching the Mesh2/Tree line examples), else 4 decimals. */
function formatNumber(v) {
  if (Number.isFinite(v) && Number.isInteger(v)) return String(v);
  return v.toFixed(4);
}

/** Build the Mesh2 line describing a flat square ground rectangle at
 * z=0, spanning [-radius, radius] on both x and y:
 *   Mesh2 m:3 tes:6 x1:-250 y1:-250 z1:0 x2:250 y2:250 z2:0 */
function formatMesh2Line(radius) {
  const r = formatNumber(radius);
  const nr = formatNumber(-radius);
  return `Mesh2 m:3 tes:6 x1:${nr} y1:${nr} z1:0 x2:${r} y2:${r} z2:0`;
}

/** trees: array of [x, y, z, h] (may be empty). Writes more_info.svs:
 *   # --lat ... --lon ... --radius ...
 *   SetLatLon <lat> <lon>
 *   BeginNewGroup ... geo=1
 *   Mesh2 m:3 tes:6 x1:... y1:... z1:0 x2:... y2:... z2:0   (if includeGround)
 *   BeginNewGroup ... geo=1
 *   Tree x:... y:... z:... h:...
 *   ...
 *
 * `SetLatLon` moves the project's own site reference (and weather
 * station) to the query point before either group is created, so
 * `geo=1` on both BeginNewGroup lines stamps them with that same
 * position as their own geoOrigin - this file's ground rectangle and
 * tree layer are geo-referenced imports exactly like buildings.svs's
 * own MeshWriter output (see that class's own comment), and
 * REANCHORGROUP can shift either group correctly if the site moves
 * later. Writing the identical SetLatLon here and in buildings.svs is
 * deliberate, not redundant: SOLARCHVISION_BIM's own geo-reference
 * history dedups by exact lon/lat match, so whichever of these two
 * files is run first establishes the site position and the other one
 * simply reuses that same reference id - both files stay independently
 * self-contained while every group they create still ends up tied to
 * the one shared site reference. Mirrors solarch_3d_common.py's
 * write_more_info_svs exactly. */
function writeMoreInfoSvs(filePath, lat, lon, radius, groundRadius, trees, includeGround) {
  const lines = [];
  lines.push(`# --lat ${formatPyFloatLike(lat)} --lon ${formatPyFloatLike(lon)} --radius ${formatPyFloatLike(radius)}`);
  lines.push(`SetLatLon ${lat.toFixed(6)} ${lon.toFixed(6)}`);
  if (includeGround) {
    lines.push("BeginNewGroup x=0 y=0 z=0 sx=1 sy=1 sz=1 rx=0 ry=0 rz=0 geo=1");
    lines.push(formatMesh2Line(groundRadius));
  }

  lines.push("BeginNewGroup x=0 y=0 z=0 sx=1 sy=1 sz=1 rx=0 ry=0 rz=0 geo=1");
  for (const [x, y, z, h] of trees) {
    lines.push(`Tree x:${x.toFixed(4)} y:${y.toFixed(4)} z:${z.toFixed(4)} h:${h.toFixed(4)}`);
  }
  fs.writeFileSync(filePath, lines.join("\n") + "\n");
}

module.exports = { formatPyFloatLike, formatNumber, formatMesh2Line, writeMoreInfoSvs };

boolean diag_XML_input = false;
boolean diag_XML_output = false;

String XML_getContent(XML xml) {
 String result = xml.getContent();
 //if (diag_XML_input) println("<" + result + ">");
 return result;
}

String XML_getString(XML xml, String tag) {
 if (diag_XML_input) print(tag + "=");
 String result = xml.getString(tag);
 if (diag_XML_input) println('"' + result + '"');
 return result;
}

// Same as XML_getString(xml, tag) above, but falls back to defaultValue
// when the attribute is missing entirely - wraps XML's own
// getString(String, String) overload, rather than its bare single-arg
// one (which silently defaults a missing attribute to null) - same
// reasoning as XML_getFloat/XML_getInt's own 3-arg overloads above.
// Needed for extraParams (faces.pde and friends): a save file written
// before that field existed has no such attribute at all, and its
// correct "this was never saved" fallback is "" (this class's own
// canonical "no extra params" value - see getExtraParamsObject()'s own
// comment), not null.
String XML_getString(XML xml, String tag, String defaultValue) {
 if (diag_XML_input) print(tag + "=");
 String result = xml.getString(tag, defaultValue);
 if (diag_XML_input) println('"' + result + '"');
 return result;
}

float XML_getFloat(XML xml, String tag) {
 if (diag_XML_input) print(tag + "=");
 float result = xml.getFloat(tag);
 if (diag_XML_input) println(result);
 return result;
}

// Same as XML_getFloat(xml, tag) above, but falls back to defaultValue
// when the attribute is missing entirely - wraps XML's own
// getFloat(String, float) overload, rather than its bare single-arg one
// (which silently defaults a missing attribute to 0). Needed for any
// field whose correct "this was never saved" fallback ISN'T 0 - e.g.
// STUDY.userZoom (viewport2D.pde), where 0 would mean an invisible,
// zero-scale graph rather than "no zoom applied" - so an older save
// file, from before that field existed at all, loads it as 1 instead.
float XML_getFloat(XML xml, String tag, float defaultValue) {
 if (diag_XML_input) print(tag + "=");
 float result = xml.getFloat(tag, defaultValue);
 if (diag_XML_input) println(result);
 return result;
}

int XML_getInt(XML xml, String tag) {
 if (diag_XML_input) print(tag + "=");
 int result = xml.getInt(tag);
 if (diag_XML_input) println(result);
 return result;
}

// Same as XML_getInt(xml, tag) above, but falls back to defaultValue
// when the attribute is missing entirely - wraps XML's own
// getInt(String, int) overload, rather than its bare single-arg one
// (which silently defaults a missing attribute to 0) - same reasoning
// as XML_getFloat's own 3-arg overload above.
int XML_getInt(XML xml, String tag, int defaultValue) {
 if (diag_XML_input) print(tag + "=");
 int result = xml.getInt(tag, defaultValue);
 if (diag_XML_input) println(result);
 return result;
}

Boolean XML_getBoolean(XML xml, String tag) {
 if (diag_XML_input) print(tag + "=");
 Boolean result = Boolean.parseBoolean(xml.getString(tag));
 if (diag_XML_input) println(result);
 return result;
}

void XML_setContent(XML xml, String value) {
 //if (diag_XML_output) println("<" + value + ">");
 xml.setContent(value);
}

void XML_setString(XML xml, String tag, String value) {
 if (diag_XML_output) {
   print(tag + "=");
   println('"' + value + '"');
 }
 xml.setString(tag, value);
}

void XML_setFloat(XML xml, String tag, float value) {
 if (diag_XML_output) {
   print(tag + "=");
   println(value);
 }
 xml.setFloat(tag, value);
}

// A latitude/longitude scalar - unlike XML_setFloat above (a thin
// wrapper over xml.setFloat(), which falls back to Java's own
// Float.toString() and can write scientific notation for a value this
// small, e.g. a longitude a user nudged to somewhere near 0: "1.0E-8"
// instead of "0.00000001") this always writes a fixed 7-decimal plain
// decimal string, the same nf()-based approach XML_setFloatArray above
// already uses for GeoReferences' own lon/lat history arrays.
//
// Why 7 places, precisely: tested by brute force (exhaustive dense
// scans at the +/-90/+/-180/360 margins, millions of random float32
// samples per magnitude band) rather than assumed. For any |value| >= 1
// degree - which covers every real site coordinate except one very
// close to the equator or the prime meridian, and every margin value
// above (90, 180, 360) - a float32's own resolution (>= ~1.19e-7 here)
// is coarser than this format's 1e-7 decimal grid, so round-tripping
// through this string is always bit-exact: save, reload, re-save and
// the stored digits never change. Below |value| = 1 degree, a float32
// can hold finer resolution than 7 decimals (e.g. ~6e-8 just under 1,
// finer still closer to 0), so the first save can round to the nearest
// 1e-7 and lose up to ~6e-8 degrees (~6mm at the equator, shrinking
// toward 0 as the value does) of the float32's own extra precision -
// but it's a one-time, stable rounding, not drift: re-saving that
// already-rounded value reproduces the exact same string every time.
// Nowhere close to anything a UI spinner or a human typing a
// coordinate could meaningfully enter, or to this project's own
// site-geometry scale. Scoped to lat/lon fields only (Station's own
// latitude/longitude, GeoReferences' currentLon/currentLat,
// hover.pde's per-point lon/lat, land3D.pde's per-texture centerLon/
// centerLat) rather than every float XML_setFloat writes project-wide
// - those are plain user-entered or derived geo-coordinates, the one
// place "1e9 or 9.9999"-style surprises actually came up. XML_getFloat
// (no dedicated getter needed) reads the result back exactly the same
// way either way, since it's just a decimal string either way - old
// save files with a scientific-notation value still load fine too.
void XML_setLatLon(XML xml, String tag, float value) {
 if (diag_XML_output) {
   print(tag + "=");
   println(value);
 }
 xml.setString(tag, nf(value, 0, 7).replace(",", "."));
}

void XML_setInt(XML xml, String tag, int value) {
 if (diag_XML_output) {
   print(tag + "=");
   println(value);
 }
 xml.setInt(tag, value);
}

void XML_setBoolean(XML xml, String tag, boolean value) {
 if (diag_XML_output) {
   print(tag + "=");
   println(value);
 }
 xml.setString(tag, Boolean.toString(value));
}

// A variable-length flat float array (an n-gon's own {x0,y0,x1,y1,...}
// corners - Sections/SolidImpacts/SolarImpacts all have one of these
// now, see sections.pde's own comment) serialized as one comma-joined
// string attribute, since XML has no array setter/getter of its own
// (XML_setFloat/XML_getFloat above are scalar-only). Kept here, not
// duplicated in each of those 3 classes' own to_XML/from_XML.
void XML_setFloatArray(XML xml, String tag, float[] values) {
 String joined = "";
 for (int i = 0; i < values.length; i++) {
   if (i > 0) joined += ",";
   joined += nf(values[i], 0, 6).replace(",", ".");
 }
 XML_setString(xml, tag, joined);
}

float[] XML_getFloatArray(XML xml, String tag) {
 String raw = XML_getString(xml, tag);
 if ((raw == null) || raw.equals("")) return new float[0];
 String[] parts = split(raw, ",");
 float[] result = new float[parts.length];
 for (int i = 0; i < parts.length; i++) {
   result[i] = float(parts[i]);
 }
 return result;
}

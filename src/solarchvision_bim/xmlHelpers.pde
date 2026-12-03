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
// decimal string - String.format's "%f" is used instead of this file's
// usual nf()-based approach (XML_setFloatArray above, the old version
// of this function) because nf() has no double overload, and %f, unlike
// %e, is defined to never use scientific notation either way;
// Locale.US pins the decimal separator to "." regardless of the
// system's own locale, same purpose as nf()'s ".replace(',', '.')"
// elsewhere in this file.
//
// This takes a double, not a float, and it has to - see the comment on
// Station's own latitude/longitude fields (station.pde) for why.
// Short version: formatting is never the problem (any value, double or
// float, has an exact binary value, and %.7f rounds that exactly); the
// problem is what happens when the saved string is read back. Tested
// by brute force (millions of samples per magnitude band, dense scans
// right at the +/-90/+/-180/360 margins): a double's own resolution
// (ULP) stays many orders of magnitude finer than this 1e-7 format grid
// across the entire realistic lat/lon range, all the way down near 0 -
// so parsing this string back into a double always lands on the one
// double that string represents, with zero ambiguity, zero drift,
// every time. A float32 cannot make that promise: below |value| = 1
// degree a float32's own resolution gets FINER than 7 decimals (not
// coarser), so rounding to 7 places and reading the result back as a
// float32 can land on a neighboring float32 instead of the original
// one - small (sub-millimeter) and stable after the first save, but
// not exact, which is the whole reason Station's latitude/longitude
// are double rather than float now. Scoped to lat/lon fields only
// (Station's own latitude/longitude, GeoReferences' currentLon/
// currentLat, hover.pde's per-point lon/lat, land3D.pde's per-texture
// centerLon/centerLat) rather than every float/double XML_setFloat
// writes project-wide - those are plain user-entered or derived geo-
// coordinates, the one place "1e9 or 9.9999"-style surprises actually
// came up.
void XML_setLatLon(XML xml, String tag, double value) {
 if (diag_XML_output) {
   print(tag + "=");
   println(value);
 }
 xml.setString(tag, String.format(java.util.Locale.US, "%.7f", value));
}

// The matching reader for XML_setLatLon above - parses straight into a
// double via XML's own getDouble(String), rather than XML_getFloat
// (which would parse into a float first, narrowing away exactly the
// extra precision XML_setLatLon/the double storage type above exist to
// keep, before ever reaching the double field it's assigned into).
// Old save files written by the previous (float, nf()-based)
// XML_setLatLon load back fine too - it's still just a plain decimal
// string either way, and getDouble(String) parses it with
// Double.parseDouble() the same way regardless of which writer
// produced it.
double XML_getLatLon(XML xml, String tag) {
 if (diag_XML_input) print(tag + "=");
 double result = xml.getDouble(tag);
 if (diag_XML_input) println(result);
 return result;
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

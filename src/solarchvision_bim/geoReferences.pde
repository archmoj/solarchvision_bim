// A simple append-only history of every real-world position
// locationLongitude/locationLatitude (globalVariables.pde) has ever
// held in this session - "the site reference" every geo:1-tagged
// command/group conversion already uses. Every path that moves it
// (SETLAT/SETLON/SETLATLON/SETLONLAT, the GUI location spinners via
// react.applyLocationChange, a map click, and gbXML/IFC/LAS
// relocate-on-import) already ends up setting locationLongitude/
// locationLatitude to the new value; nothing in this file needs to
// hook any of those call sites directly - currentGeoRefId() below
// just lazily records whatever locationLongitude/locationLatitude
// currently are, from wherever a geo:1-tagged group is created or
// re-anchored.
//
// "Current" is always the LAST entry (num) - this is deliberately
// append-only, never edited in place, so a group's own stamped id
// (BEGINNEWGROUP's geoOrigin.ref, extraCommands.pde) is a permanent,
// unambiguous record of "which position was active when this group
// was tagged." Re-anchoring (__REANCHORGROUP__) becomes a plain
// integer comparison - storedRef == currentGeoRefId() - instead of
// comparing floats (and the "did it actually move, or is this just
// rounding noise" question that implies).
//
// Each entry is two floats - even a long session with thousands of
// moves costs a few KB, so entries are never purged.
class GeoReferences {

  float[] Lon = new float[0];
  float[] Lat = new float[0];
  int num = 0;

  // Appends (lon, lat) as a new reference, unless it's identical to
  // the most recent one (no real move happened since the last call -
  // e.g. two create commands in a row with nothing moving in
  // between), and returns the id (1-based) that now represents this
  // position - either the new entry, or the already-current one.
  int record (float lon, float lat) {
    if ((this.num > 0) && (this.Lon[this.num - 1] == lon) && (this.Lat[this.num - 1] == lat)) {
      return this.num;
    }
    this.Lon = append(this.Lon, lon);
    this.Lat = append(this.Lat, lat);
    this.num++;
    return this.num;
  }

  float getLon (int id) {
    return ((id >= 1) && (id <= this.num)) ? this.Lon[id - 1] : 0;
  }

  float getLat (int id) {
    return ((id >= 1) && (id <= this.num)) ? this.Lat[id - 1] : 0;
  }

  void to_XML (XML xml) {
    XML child = xml.addChild("geoReferences");
    XML_setFloatArray(child, "lon", this.Lon);
    XML_setFloatArray(child, "lat", this.Lat);
  }

  // A file saved before this feature existed has no "geoReferences"
  // child at all - leaves the history empty, same as a brand new
  // project; loadProject.pde's own resync (right after this call)
  // falls back to STATION's own lat/lon in that case, exactly as
  // update_station(0) would have derived it anyway.
  void from_XML (XML xml) {
    this.Lon = new float[0];
    this.Lat = new float[0];
    this.num = 0;
    XML child = xml.getChild("geoReferences");
    if (child == null) return;
    this.Lon = XML_getFloatArray(child, "lon");
    this.Lat = XML_getFloatArray(child, "lat");
    this.num = this.Lon.length;
  }
}

GeoReferences allGeoRefs = new GeoReferences();

// The one thing BEGINNEWGROUP's geo:1 stamp and __REANCHORGROUP__
// both need: "what id represents right now." Lazily records the
// current locationLongitude/locationLatitude (a no-op if nothing
// moved since the last call) rather than requiring every move path
// to separately remember to call into this file - see this file's own
// header comment for why that's safe.
int currentGeoRefId () {
  return allGeoRefs.record(locationLongitude, locationLatitude);
}

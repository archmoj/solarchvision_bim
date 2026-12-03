// A history of every real-world position locationLongitude/
// locationLatitude (globalVariables.pde) has ever held - "the site
// reference" every geo:1-tagged command/group conversion already
// uses. Every path that moves it (SETLAT/SETLON/SETLATLON/SETLONLAT,
// the GUI location spinners via react.applyLocationChange, a map
// click, and gbXML/IFC/LAS relocate-on-import) already ends up
// setting locationLongitude/locationLatitude to the new value;
// nothing in this file needs to hook any of those call sites directly
// - currentGeoRefId() below just lazily records whatever
// locationLongitude/locationLatitude currently are, from wherever a
// geo:1-tagged group is created or re-anchored, or GOTOGEOREF
// (extraCommands.pde) is asked to jump back to an earlier one.
//
// Matching is by exact lon/lat equality, and scans the WHOLE history,
// not just the latest entry: moving back to a position this app has
// already been at reuses that position's own original id rather than
// minting a new one - unlike an ordinary move, lon/lat really can
// only mean one place (no two different real-world points share an
// exact lon/lat pair, elevation aside - see this file's own note on
// why elevation isn't part of this), so collapsing repeat visits onto
// one id is always correct, and it means a group re-anchored once to
// a position is automatically still "current" the next time the site
// comes back to it, with no second re-anchor needed. "Current" is
// whichever id the latest recordPosition() call matched or appended - tracked
// explicitly (currentId), not assumed to be the last array slot,
// since a reuse can point back into an earlier one.
//
// Elevation is deliberately left out of the matching entirely (not
// just unused for it) - two different real-world points essentially
// never share an exact lon/lat (a bridge deck and the road beneath it
// being the one realistic exception), and folding elevation into the
// identity math for that one case would mean every comparison in
// this file - and BEGINNEWGROUP's/REANCHORGROUP's own "is this group
// still current" check built on top of it - would need a third
// coordinate most callers never have a reason to supply. Kept simple:
// lon/lat only.
//
// Each entry is two floats - even a long session with thousands of
// moves costs a few KB, so entries are never purged.
class GeoReferences {

  float[] Lon = new float[0];
  float[] Lat = new float[0];
  int num = 0;
  int currentId = 0;

  // Reuses an existing entry's id if (lon, lat) exactly matches one
  // already in the history (wherever it sits, not just the latest),
  // otherwise appends a new one - either way, returns the id (1-based)
  // that's now current.
  int recordPosition (float lon, float lat) {
    for (int i = 0; i < this.num; i++) {
      if ((this.Lon[i] == lon) && (this.Lat[i] == lat)) {
        this.currentId = i + 1;
        return this.currentId;
      }
    }
    this.Lon = append(this.Lon, lon);
    this.Lat = append(this.Lat, lat);
    this.num++;
    this.currentId = this.num;
    return this.currentId;
  }

  float getLon (int id) {
    return ((id >= 1) && (id <= this.num)) ? this.Lon[id - 1] : 0;
  }

  float getLat (int id) {
    return ((id >= 1) && (id <= this.num)) ? this.Lat[id - 1] : 0;
  }

  // Saves the live "current" lon/lat alongside the array itself,
  // rather than leaving a loader to assume current == the last array
  // entry - true before reuse existed, but no longer: reusing an
  // earlier id can leave the array's own last entry representing
  // somewhere the site isn't currently at all.
  void to_XML (XML xml) {
    XML child = xml.addChild("geoReferences");
    XML_setLatLon(child, "currentLon", locationLongitude);
    XML_setLatLon(child, "currentLat", locationLatitude);
    XML_setFloatArray(child, "lon", this.Lon);
    XML_setFloatArray(child, "lat", this.Lat);
  }

  // A file saved before this feature existed has no "geoReferences"
  // child at all - leaves the history empty and locationLongitude/
  // locationLatitude untouched; parseXmlVariables.pde's own caller
  // falls back to STATION's own lat/lon in that case, exactly as
  // update_station(0) would have derived it anyway.
  void from_XML (XML xml) {
    this.Lon = new float[0];
    this.Lat = new float[0];
    this.num = 0;
    this.currentId = 0;
    XML child = xml.getChild("geoReferences");
    if (child == null) return;
    this.Lon = XML_getFloatArray(child, "lon");
    this.Lat = XML_getFloatArray(child, "lat");
    this.num = this.Lon.length;
    locationLongitude = XML_getLatLon(child, "currentLon");
    locationLatitude = XML_getLatLon(child, "currentLat");
    // recordPosition()'s own history array is float[] (unchanged - see this
    // file's own top-of-class Lon/Lat fields above); locationLongitude/
    // locationLatitude are double now (station.pde), so this narrows
    // explicitly for that call only, same as currentGeoRefId() below.
    this.recordPosition((float) locationLongitude, (float) locationLatitude); // reconciles currentId against the just-restored array
  }
}

GeoReferences allGeoRefs = new GeoReferences();

// The one thing BEGINNEWGROUP's geo:1 stamp and __REANCHORGROUP__
// both need: "what id represents right now." Lazily records the
// current locationLongitude/locationLatitude (a no-op if nothing
// moved, or a reuse if the site is back at an earlier position) rather
// than requiring every move path to separately remember to call into
// this file - see this file's own header comment for why that's safe.
int currentGeoRefId () {
  return allGeoRefs.recordPosition((float) locationLongitude, (float) locationLatitude);
}

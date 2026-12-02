import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// GeoReferences (geoReferences.pde, new this session) - the append-only
// history of every position locationLongitude/locationLatitude has
// held, and currentGeoRefId()'s lazy-record helper built on top of it.
// Covers: recording a genuinely new position vs. a repeat of the same
// one (dedup against only the latest entry, never the whole history),
// id lookups, the to_XML/from_XML round trip, and currentGeoRefId()
// itself tracking the live globals.
class GeoReferencesTest {

  private solarchvision_bim app;
  private static final float EPS = 0.0001f;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  @Test
  void record_firstCall_startsHistoryAtId1 () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id = refs.record(-79.4f, 43.7f);

    assertEquals(1, id);
    assertEquals(1, refs.num);
    assertEquals(-79.4f, refs.getLon(1), EPS);
    assertEquals(43.7f, refs.getLat(1), EPS);
  }

  @Test
  void record_sameLonLatAsLatest_doesNotAppend_returnsSameId () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.record(-79.4f, 43.7f);
    int id2 = refs.record(-79.4f, 43.7f); // nothing moved

    assertEquals(id1, id2);
    assertEquals(1, refs.num); // no second entry
  }

  @Test
  void record_differentLonLat_appendsANewId_keepsTheOldOneIntact () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.record(-79.4f, 43.7f);
    int id2 = refs.record(-79.5f, 43.8f);

    assertEquals(1, id1);
    assertEquals(2, id2);
    assertEquals(2, refs.num);
    // The old entry is still there, unchanged, under its own id - this
    // is append-only, never edited in place.
    assertEquals(-79.4f, refs.getLon(1), EPS);
    assertEquals(43.7f, refs.getLat(1), EPS);
    assertEquals(-79.5f, refs.getLon(2), EPS);
    assertEquals(43.8f, refs.getLat(2), EPS);
  }

  @Test
  void record_movedAwayAndBack_isAThirdDistinctId_notDedupedAgainstTheFirst () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.record(-79.4f, 43.7f);
    int id2 = refs.record(-79.5f, 43.8f);
    int id3 = refs.record(-79.4f, 43.7f); // back to the first position

    assertEquals(1, id1);
    assertEquals(2, id2);
    // Dedup only ever looks at the latest entry, not the whole history
    // - a later return to an earlier real-world position is still a
    // new, later point in time and gets its own id.
    assertEquals(3, id3);
    assertEquals(3, refs.num);
  }

  @Test
  void getLon_getLat_outOfRangeId_returnZero () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();
    refs.record(-79.4f, 43.7f);

    assertEquals(0, refs.getLon(0), EPS);
    assertEquals(0, refs.getLat(0), EPS);
    assertEquals(0, refs.getLon(2), EPS);
    assertEquals(0, refs.getLat(2), EPS);
  }

  @Test
  void toXmlFromXml_roundTripsTheWholeHistory () {
    solarchvision_bim.GeoReferences original = app.new GeoReferences();
    original.record(-79.4f, 43.7f);
    original.record(-79.5f, 43.8f);
    original.record(-79.6f, 43.9f);

    processing.data.XML root = new processing.data.XML("root");
    original.to_XML(root);

    solarchvision_bim.GeoReferences loaded = app.new GeoReferences();
    loaded.from_XML(root);

    assertEquals(3, loaded.num);
    assertEquals(-79.4f, loaded.getLon(1), EPS);
    assertEquals(43.7f, loaded.getLat(1), EPS);
    assertEquals(-79.5f, loaded.getLon(2), EPS);
    assertEquals(43.8f, loaded.getLat(2), EPS);
    assertEquals(-79.6f, loaded.getLon(3), EPS);
    assertEquals(43.9f, loaded.getLat(3), EPS);
  }

  @Test
  void fromXml_noGeoReferencesChild_leavesHistoryEmpty () {
    // An older save file (or one with nothing saved yet) has no
    // "geoReferences" child at all - from_XML should leave the
    // history empty rather than throw.
    processing.data.XML root = new processing.data.XML("root");

    solarchvision_bim.GeoReferences loaded = app.new GeoReferences();
    loaded.from_XML(root);

    assertEquals(0, loaded.num);
  }

  @Test
  void currentGeoRefId_tracksTheLiveGlobals_dedupingRepeatsAndNoOpChanges () {
    app.locationLongitude = -79.4f;
    app.locationLatitude = 43.7f;

    int id1 = app.currentGeoRefId();
    int id2 = app.currentGeoRefId(); // asked again, nothing moved
    assertEquals(id1, id2);

    app.locationLongitude = -79.5f;
    app.locationLatitude = 43.8f;
    int id3 = app.currentGeoRefId();
    assertTrue(id3 > id2);
  }
}

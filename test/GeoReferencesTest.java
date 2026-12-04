import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// GeoReferences (geoReferences.pde, new this session) - the history
// of every position locationLongitude/locationLatitude has held, and
// currentGeoRefId()'s lazy-record helper built on top of it. Covers:
// recording a genuinely new position vs. a repeat of one already in
// the history anywhere (not just the latest entry) - reusing its
// original id rather than minting a duplicate - id lookups, the
// to_XML/from_XML round trip (including the explicit "current"
// lon/lat it saves alongside the array), and currentGeoRefId() itself
// tracking the live globals.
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

    int id = refs.recordPosition(-79.4f, 43.7f);

    assertEquals(1, id);
    assertEquals(1, refs.num);
    assertEquals(1, refs.currentId);
    assertEquals(-79.4f, refs.getLon(1), EPS);
    assertEquals(43.7f, refs.getLat(1), EPS);
  }

  @Test
  void record_sameLonLatAsLatest_doesNotAppend_returnsSameId () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.recordPosition(-79.4f, 43.7f);
    int id2 = refs.recordPosition(-79.4f, 43.7f); // nothing moved

    assertEquals(id1, id2);
    assertEquals(1, refs.num); // no second entry
  }

  @Test
  void record_differentLonLat_appendsANewId_keepsTheOldOneIntact () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.recordPosition(-79.4f, 43.7f);
    int id2 = refs.recordPosition(-79.5f, 43.8f);

    assertEquals(1, id1);
    assertEquals(2, id2);
    assertEquals(2, refs.num);
    // The old entry is still there, unchanged, under its own id - this
    // is append-only on genuinely new positions, never edited in place.
    assertEquals(-79.4f, refs.getLon(1), EPS);
    assertEquals(43.7f, refs.getLat(1), EPS);
    assertEquals(-79.5f, refs.getLon(2), EPS);
    assertEquals(43.8f, refs.getLat(2), EPS);
  }

  @Test
  void record_movedAwayAndBack_reusesTheOriginalId_doesNotAppendADuplicate () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();

    int id1 = refs.recordPosition(-79.4f, 43.7f);
    int id2 = refs.recordPosition(-79.5f, 43.8f);
    int id3 = refs.recordPosition(-79.4f, 43.7f); // back to the first position

    assertEquals(1, id1);
    assertEquals(2, id2);
    // Matching scans the whole history, not just the latest entry - a
    // later return to an earlier real-world position reuses that
    // position's own id rather than minting a duplicate.
    assertEquals(1, id3);
    assertEquals(2, refs.num); // no third entry was appended
    assertEquals(1, refs.currentId); // current points back at the reused id
  }

  @Test
  void record_afterReuse_currentIdCanPointBeforeTheLastArraySlot () {
    // The property record_movedAwayAndBack_... above depends on:
    // "current" isn't always the last array index once reuse exists.
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();
    refs.recordPosition(-79.4f, 43.7f); // id 1
    refs.recordPosition(-79.5f, 43.8f); // id 2 - this is refs.num
    refs.recordPosition(-79.4f, 43.7f); // reuses id 1

    assertEquals(2, refs.num);
    assertEquals(1, refs.currentId);
    assertNotEquals(refs.num, refs.currentId);
  }

  @Test
  void getLon_getLat_outOfRangeId_returnZero () {
    solarchvision_bim.GeoReferences refs = app.new GeoReferences();
    refs.recordPosition(-79.4f, 43.7f);

    assertEquals(0, refs.getLon(0), EPS);
    assertEquals(0, refs.getLat(0), EPS);
    assertEquals(0, refs.getLon(2), EPS);
    assertEquals(0, refs.getLat(2), EPS);
  }

  @Test
  void toXmlFromXml_roundTripsTheWholeHistory_andTheCurrentPosition () {
    solarchvision_bim.GeoReferences original = app.new GeoReferences();
    app.locationLongitude = -79.4f;
    app.locationLatitude = 43.7f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude);
    app.locationLongitude = -79.5f;
    app.locationLatitude = 43.8f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude);
    app.locationLongitude = -79.6f;
    app.locationLatitude = 43.9f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude);

    processing.data.XML root = new processing.data.XML("root");
    original.to_XML(root); // saves the array AND today's current lon/lat (-79.6/43.9)

    // Clobber everything, as a fresh load would find it.
    app.locationLongitude = 0;
    app.locationLatitude = 0;
    solarchvision_bim.GeoReferences loaded = app.new GeoReferences();

    loaded.from_XML(root);

    assertEquals(3, loaded.num);
    assertEquals(-79.4f, loaded.getLon(1), EPS);
    assertEquals(43.7f, loaded.getLat(1), EPS);
    assertEquals(-79.5f, loaded.getLon(2), EPS);
    assertEquals(43.8f, loaded.getLat(2), EPS);
    assertEquals(-79.6f, loaded.getLon(3), EPS);
    assertEquals(43.9f, loaded.getLat(3), EPS);
    // from_XML() also restores the live globals directly, and
    // reconciles currentId against the just-restored array.
    assertEquals(-79.6f, app.locationLongitude, EPS);
    assertEquals(43.9f, app.locationLatitude, EPS);
    assertEquals(3, loaded.currentId);
  }

  @Test
  void toXmlFromXml_currentPositionCanBeEarlierThanTheLastArraySlot () {
    // Exercises the reuse case through the actual persistence path:
    // the array's own last entry is NOT where the site currently is.
    solarchvision_bim.GeoReferences original = app.new GeoReferences();
    app.locationLongitude = -79.4f;
    app.locationLatitude = 43.7f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude); // id 1
    app.locationLongitude = -79.5f;
    app.locationLatitude = 43.8f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude); // id 2
    app.locationLongitude = -79.4f;
    app.locationLatitude = 43.7f;
    original.recordPosition((float) app.locationLongitude, (float) app.locationLatitude); // reuses id 1 - back to it

    processing.data.XML root = new processing.data.XML("root");
    original.to_XML(root);

    app.locationLongitude = 0;
    app.locationLatitude = 0;
    solarchvision_bim.GeoReferences loaded = app.new GeoReferences();
    loaded.from_XML(root);

    assertEquals(2, loaded.num); // still only 2 distinct positions ever recorded
    assertEquals(1, loaded.currentId); // but current is id 1, not id 2 (the last slot)
    assertEquals(-79.4f, app.locationLongitude, EPS);
    assertEquals(43.7f, app.locationLatitude, EPS);
  }

  @Test
  void fromXml_noGeoReferencesChild_leavesHistoryEmpty_andGlobalsUntouched () {
    // An older save file (or one with nothing saved yet) has no
    // "geoReferences" child at all - from_XML should leave the
    // history empty rather than throw, and leave locationLongitude/
    // locationLatitude exactly as they were (the caller - see
    // parseXmlVariables.pde - is the one that falls back to STATION
    // in this case).
    processing.data.XML root = new processing.data.XML("root");
    app.locationLongitude = 11.11f;
    app.locationLatitude = 22.22f;

    solarchvision_bim.GeoReferences loaded = app.new GeoReferences();
    loaded.from_XML(root);

    assertEquals(0, loaded.num);
    assertEquals(11.11f, app.locationLongitude, EPS);
    assertEquals(22.22f, app.locationLatitude, EPS);
  }

  @Test
  void currentGeoRefId_tracksTheLiveGlobals_dedupingRepeatsAndReusingEarlierOnes () {
    app.locationLongitude = -79.4f;
    app.locationLatitude = 43.7f;

    int id1 = app.currentGeoRefId();
    int id2 = app.currentGeoRefId(); // asked again, nothing moved
    assertEquals(id1, id2);

    app.locationLongitude = -79.5f;
    app.locationLatitude = 43.8f;
    int id3 = app.currentGeoRefId();
    assertTrue(id3 > id2);

    app.locationLongitude = -79.4f; // back to the first position
    app.locationLatitude = 43.7f;
    int id4 = app.currentGeoRefId();
    assertEquals(id1, id4); // reused, not a new id
  }
}

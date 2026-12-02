import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// __GOTOGEOREF__ (extraCommands.pde, new this session) - jumps the
// site reference back to a position already recorded in allGeoRefs
// by its id, instead of re-typing its exact lon/lat. Covers: jumping
// to an earlier recorded id, jumping to whichever id is already
// current (a no-op), and the "no such id" / missing-param hints.
class GotoGeoRefTest {

  private solarchvision_bim app;
  private static final float EPS = 0.0001f;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.build_allActions();
  }

  @Test
  void gotoGeoRef_jumpsBackToAnEarlierRecordedId () {
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f;
    int refA = app.currentGeoRefId(); // ref 1

    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f;
    app.currentGeoRefId(); // ref 2 - current moves on

    String hint = app.runScriptLine("GotoGeoRef ref:" + refA);

    assertEquals("", hint);
    assertEquals(-79.30f, app.locationLongitude, EPS);
    assertEquals(43.60f, app.locationLatitude, EPS);
    // Moving back there this way goes through the same record() path
    // as any other move, so it's recognized as a reuse too, not a
    // third new entry.
    assertEquals(refA, app.currentGeoRefId());
    assertEquals(2, app.allGeoRefs.num);
  }

  @Test
  void gotoGeoRef_alsoMovesStation_sameAsSetLatLonWould () {
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f;
    int refA = app.currentGeoRefId();

    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f;
    app.currentGeoRefId();

    app.runScriptLine("GotoGeoRef ref:" + refA);

    // __GOTOGEOREF__ hands off to __SETLATLON__, so STATION follows
    // the move exactly as it would for a typed-out SetLatLon.
    assertEquals(-79.30f, app.STATION.getLongitude(), EPS);
    assertEquals(43.60f, app.STATION.getLatitude(), EPS);
  }

  @Test
  void gotoGeoRef_jumpingToTheAlreadyCurrentId_isAHarmlessNoOp () {
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f;
    int refA = app.currentGeoRefId();

    String hint = app.runScriptLine("GotoGeoRef ref:" + refA);

    assertEquals("", hint);
    assertEquals(-79.30f, app.locationLongitude, EPS);
    assertEquals(43.60f, app.locationLatitude, EPS);
    assertEquals(1, app.allGeoRefs.num);
  }

  @Test
  void gotoGeoRef_idNeverRecorded_returnsHint_doesNotMoveAnything () {
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f;
    app.currentGeoRefId(); // only ref 1 exists

    String hint = app.runScriptLine("GotoGeoRef ref:5");

    assertFalse(hint.isEmpty());
    assertEquals(-79.30f, app.locationLongitude, EPS); // untouched
    assertEquals(43.60f, app.locationLatitude, EPS);
  }

  @Test
  void gotoGeoRef_idZeroOrMissing_returnsHint_doesNotThrow () {
    assertFalse(app.runScriptLine("GotoGeoRef ref:0").isEmpty());
    assertFalse(app.runScriptLine("GotoGeoRef").isEmpty());
  }
}

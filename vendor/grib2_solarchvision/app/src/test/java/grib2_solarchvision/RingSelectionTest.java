package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Unit tests for App.wantsRing1/wantsRing2/ringPointCount - the KM
 * semantics behind one stationAndNearbyPoints+=KM,LAT,LON[,NAME] entry
 * (see the doc comment just above exportRunSamplesXML in App.java, and the
 * stationAndNearbyPoints+= parsing comment it cross-references):
 *
 *   km == 0           -> ring0 only  (1 point)
 *   km == -1           -> ring0+ring1 (5 points), never ring2 - the one
 *                          recognized negative sentinel
 *   any other km < 0   -> behaves the same as km == 0 (ring0 only)
 *   km > 0, ensemble    -> ring0+ring1 (5 points) - ring2 stays capped off
 *                          on an ensemble domain regardless of km, since
 *                          each ring2 point already costs ~DATA_numMembers
 *                          samples
 *   km > 0, deterministic -> ring0+ring1+ring2 (13 points)
 *
 * These three methods were pulled directly out of exportRunSamplesXML (same
 * logic, same call site - see the "pulled out as their own pure functions"
 * comment there) specifically so this behavior is testable on its own,
 * without needing a full GRIB2 grid, domain, or XML export to exercise it.
 */
class RingSelectionTest {

  @Test
  void kmZero_ring0Only () {
    App app = GribTestSupport.newApp();
    assertFalse(app.wantsRing1(0));
    assertFalse(app.wantsRing2(0, false));
    assertEquals(1, app.ringPointCount(0, false));
  }

  @Test
  void kmNegativeOne_sentinel_ring0PlusRing1Only () {
    App app = GribTestSupport.newApp();
    assertTrue(app.wantsRing1(-1));
    assertFalse(app.wantsRing2(-1, false));
    assertEquals(5, app.ringPointCount(-1, false));

    // Ensemble-ness doesn't change the -1 sentinel's own behavior - ring2
    // was already excluded by km itself, not by isEnsemble.
    assertTrue(app.wantsRing1(-1));
    assertFalse(app.wantsRing2(-1, true));
    assertEquals(5, app.ringPointCount(-1, true));
  }

  @Test
  void kmOtherNegative_behavesLikeZero () {
    // -1 is the ONE recognized sentinel - any other negative value is not
    // special-cased and falls through to ring0-only, same as km == 0.
    App app = GribTestSupport.newApp();
    assertFalse(app.wantsRing1(-5));
    assertFalse(app.wantsRing2(-5, false));
    assertEquals(1, app.ringPointCount(-5, false));
  }

  @Test
  void kmPositive_deterministicDomain_allThreeRings () {
    App app = GribTestSupport.newApp();
    assertTrue(app.wantsRing1(10));
    assertTrue(app.wantsRing2(10, false));
    assertEquals(13, app.ringPointCount(10, false));
  }

  @Test
  void kmPositive_ensembleDomain_ring2StaysCappedOff () {
    // Same positive km as above, but ensemble=true: ring1 is unaffected,
    // ring2 is excluded regardless of km.
    App app = GribTestSupport.newApp();
    assertTrue(app.wantsRing1(10));
    assertFalse(app.wantsRing2(10, true));
    assertEquals(5, app.ringPointCount(10, true));
  }
}

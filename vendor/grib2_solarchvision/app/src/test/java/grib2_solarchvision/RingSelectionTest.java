package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Unit tests for Grib2RingSelection.wantsRing1/wantsRing2/ringPointCount -
 * the KM semantics behind one stationAndNearbyPoints+=KM,LAT,LON[,NAME]
 * entry (see Grib2RingSelection's own doc comment, and the
 * stationAndNearbyPoints+= parsing comment in App.java it cross-
 * references):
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
 * These three methods live in Grib2RingSelection - a separate,
 * dependency-free file (see its own doc comment) - specifically so this
 * test file needs nothing but that class and a JUnit jar: no App, no
 * Processing, no Guava, no network. See test/run_pure_tests_offline.sh
 * for running this file (plus NumericDecodeHelpersTest) with nothing but
 * a plain javac/java, anywhere.
 *
 * See AppDelegatesToCodecTest for the (separate, App/Gradle-only) check
 * that App's own wantsRing1/wantsRing2/ringPointCount actually delegate
 * here correctly.
 */
class RingSelectionTest {

  @Test
  void kmZero_ring0Only () {
    assertFalse(Grib2RingSelection.wantsRing1(0));
    assertFalse(Grib2RingSelection.wantsRing2(0, false));
    assertEquals(1, Grib2RingSelection.ringPointCount(0, false));
  }

  @Test
  void kmNegativeOne_sentinel_ring0PlusRing1Only () {
    assertTrue(Grib2RingSelection.wantsRing1(-1));
    assertFalse(Grib2RingSelection.wantsRing2(-1, false));
    assertEquals(5, Grib2RingSelection.ringPointCount(-1, false));

    // Ensemble-ness doesn't change the -1 sentinel's own behavior - ring2
    // was already excluded by km itself, not by isEnsemble.
    assertTrue(Grib2RingSelection.wantsRing1(-1));
    assertFalse(Grib2RingSelection.wantsRing2(-1, true));
    assertEquals(5, Grib2RingSelection.ringPointCount(-1, true));
  }

  @Test
  void kmOtherNegative_behavesLikeZero () {
    // -1 is the ONE recognized sentinel - any other negative value is not
    // special-cased and falls through to ring0-only, same as km == 0.
    assertFalse(Grib2RingSelection.wantsRing1(-5));
    assertFalse(Grib2RingSelection.wantsRing2(-5, false));
    assertEquals(1, Grib2RingSelection.ringPointCount(-5, false));
  }

  @Test
  void kmPositive_deterministicDomain_allThreeRings () {
    assertTrue(Grib2RingSelection.wantsRing1(10));
    assertTrue(Grib2RingSelection.wantsRing2(10, false));
    assertEquals(13, Grib2RingSelection.ringPointCount(10, false));
  }

  @Test
  void kmPositive_ensembleDomain_ring2StaysCappedOff () {
    // Same positive km as above, but ensemble=true: ring1 is unaffected,
    // ring2 is excluded regardless of km.
    assertTrue(Grib2RingSelection.wantsRing1(10));
    assertFalse(Grib2RingSelection.wantsRing2(10, true));
    assertEquals(5, Grib2RingSelection.ringPointCount(10, true));
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// findNAEFSNearestStation() (updateNAEFS.pde) - a
// plain nearest-of-coords lookup that sets STATION's own
// naefsForecastFilename to whichever naefsForecastCoordinates
// entry is closest to STATION's current lon/lat. Only the lookup itself
// is covered here; updateStation.pde's own reloadClimateDataIfStation
// MovedAway() (ReloadClimateDataIfStationMovedAwayTest.java) covers WHEN
// this actually gets called from a command-line SETLAT/SETLON/SETLATLON/
// SETLONLAT move - calling this unconditionally on every ordinary load,
// rather than only on an actual large-enough relocation, is exactly what
// broke test/image/README.md's whole image-regression suite the first
// time this was attempted (ebaeecd4aa92, reverted in a9ddae2c93cd) - see
// that function's own comment.
class FindEnsembleForecastNearestStationTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  private solarchvision_bim.STATION gridPointAt (String filename, float lon, float lat) {
    solarchvision_bim.STATION s = app.new STATION();
    s.setNaefsForecastFilename(filename);
    s.setLongitude(lon);
    s.setLatitude(lat);
    return s;
  }

  @Test
  void setsStationFilenameToTheClosestGridPointByCurrentStationPosition () {
    app.STATION.setLongitude(0);
    app.STATION.setLatitude(0);
    app.STATION.setNaefsForecastFilename("STALE");

    app.naefsForecastCoordinates = new solarchvision_bim.STATION[] {
      gridPointAt("FAR_GRID", 10, 10),
      gridPointAt("NEAREST_GRID", 1, 1),
      gridPointAt("MEDIUM_GRID", -5, -5)
    };

    app.findNAEFSNearestStation();

    assertEquals("NEAREST_GRID", app.STATION.getNaefsForecastFilename());
  }

  @Test
  void reComputesWhenStationHasMoved_notStaleFromAPreviousCall () {
    app.naefsForecastCoordinates = new solarchvision_bim.STATION[] {
      gridPointAt("WEST_GRID", -50, 0),
      gridPointAt("EAST_GRID", 50, 0)
    };

    app.STATION.setLongitude(-50);
    app.STATION.setLatitude(0);
    app.findNAEFSNearestStation();
    assertEquals("WEST_GRID", app.STATION.getNaefsForecastFilename());

    // STATION moves - a second call must reflect the new position, not
    // keep returning the first result.
    app.STATION.setLongitude(50);
    app.STATION.setLatitude(0);
    app.findNAEFSNearestStation();
    assertEquals("EAST_GRID", app.STATION.getNaefsForecastFilename());
  }

  @Test
  void doesNothingWhenCoordinatesHaveNotBeenLoadedYet () {
    app.naefsForecastCoordinates = null;
    app.STATION.setNaefsForecastFilename("UNCHANGED");

    assertDoesNotThrow(() -> app.findNAEFSNearestStation());

    assertEquals("UNCHANGED", app.STATION.getNaefsForecastFilename());
  }
}

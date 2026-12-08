package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

/**
 * Regression test for GRIB2CLASS.readGrib2Members()'s byte/bit-level decode
 * path - in particular the Section 7 (Data Section) offset arithmetic
 * ("Bitmap_beginPointer = nPointer + 6") that this decoder relies on to find
 * the first packed-data octet.
 *
 * Why this test exists: that "+6" was independently questioned (someone
 * suggested it should be "+5", reasoning from the fact that Section 7's own
 * header is 5 octets - 4 for length, 1 for the section number). "+5" is
 * wrong for *this* code specifically, because its `nPointer` convention
 * tracks one byte *before* each section's first octet rather than sitting on
 * it (confirmed by "nPointer = -1" at the very start of the file, one byte
 * before Section 0's own first octet at absolute index 0). "+6" is what
 * correctly lands on Section 7's real first data octet given that
 * convention. This test locks that behavior in with a real, independently-
 * built GRIB2 message rather than relying on code-reading alone.
 *
 * The fixture (simple-packing-ramp-496pts.grib2) was NOT built by hand: it
 * was generated with ecCodes (grib_set/codes_set_values against the stock
 * "regular_ll_sfc_grib2" sample, Grid Definition Template 3.0 / Lat-Lon,
 * Product Definition Template 4.0 / deterministic, Data Representation
 * Template 5.0 / simple packing, no bitmap, 16x31 = 496 points), with every
 * grid point set to the known ramp "index % 50" (0,1,2,...,49,0,1,...). The
 * decoded bytes were independently verified bit-for-bit against that same
 * known ramp with a standalone Python unpacker (manually walking the same
 * reference/binary-scale/decimal-scale formula this decoder uses) before
 * being committed here, so this fixture's *correct* decode is known
 * precisely, by a path with no dependency on this project's own code.
 *
 * This test could not be executed against the real Gradle/JUnit toolchain
 * in the sandbox that wrote it (no network access to Maven Central / the
 * Gradle Plugin Portal / services.gradle.org from that environment -
 * verified by trying). It is written and reasoned through as carefully as
 * that constraint allows, but it still needs a real CI run (this project's
 * own GitHub Actions, which does have full network access) to be confirmed
 * passing before being relied on.
 */
class Grib2DecodeTest {

    /**
     * Sets the four DATA_num* statics App's own instance-field array
     * allocations depend on (gridYear, gridMonth, allDataValues, etc. are
     * all sized off these). They default to -1 and are normally only set
     * inside setup(); without this, "new App()" throws
     * NegativeArraySizeException before a test even gets to readGrib2Members().
     */
    private static void setMinimalDataDimensions() {
        App.DATA_numTimes = 1;
        App.DATA_numLayers = 1;
        App.DATA_numLevels = 1;
        App.DATA_numMembers = 1;
    }

    private static byte[] loadFixture(String resourceName) throws IOException {
        try (InputStream in = Grib2DecodeTest.class.getResourceAsStream(resourceName)) {
            assertNotNull(in, "Test fixture not found on classpath: " + resourceName);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) != -1) {
                out.write(buf, 0, n);
            }
            return out.toByteArray();
        }
    }

    @Test
    void decodesSimplePackingGridAgainstKnownRamp() throws IOException {
        byte[] fileBytes = loadFixture("simple-packing-ramp-496pts.grib2");
        assertEquals(1667, fileBytes.length, "Fixture file size changed - regenerate expected values if this is intentional");

        // readGrib2Members() reads DATA_numMembers (a static App field) to size
        // this.DataValues before decoding; this fixture is a single
        // deterministic (non-ensemble) message. The other three DATA_num*
        // statics default to -1 (they're normally set inside setup(), which
        // a unit test never calls) and several of App's own instance fields
        // are allocated straight off them (e.g. "gridYear = new
        // int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers]"
        // at line ~7493) - so "new App()" itself throws
        // NegativeArraySizeException unless all four are set first.
        setMinimalDataDimensions();

        App app = new App();
        App.GRIB2CLASS grid = app.new GRIB2CLASS();
        grid.fileBytes = fileBytes;

        grid.readGrib2Members(1);

        assertEquals(496, grid.Nx * grid.Ny, "Grid point count (Nx * Ny) should match the fixture's 16x31 Lat-Lon grid");
        assertNotNull(grid.DataValues);
        assertEquals(1, grid.DataValues.length, "One member was requested");
        assertEquals(496, grid.DataValues[0].length);

        // Full-grid check, not just the first few points: a wrong Section 7
        // offset (e.g. "+5" instead of "+6") would shift every subsequent
        // 24-bit value by one byte, which would not merely be "slightly
        // wrong" - it desyncs the whole bitstream, so checking only point 0
        // could in principle still pass by coincidence. Checking all 496
        // guards against that.
        float[] decoded = grid.DataValues[0];
        for (int i = 0; i < decoded.length; i++) {
            float expected = (float) (i % 50);
            assertEquals(expected, decoded[i], 0.001f, "Mismatch at grid point " + i);
        }
    }

    @Test
    void decodedValuesCrossGroupBoundariesCleanly() throws IOException {
        // A narrower, more human-readable companion to the full-grid check
        // above: specifically the points right around where the ramp wraps
        // (index 49 -> 50, value 49 -> 0), which is exactly the kind of
        // boundary a one-byte bitstream desync would visibly scramble.
        byte[] fileBytes = loadFixture("simple-packing-ramp-496pts.grib2");
        setMinimalDataDimensions();

        App app = new App();
        App.GRIB2CLASS grid = app.new GRIB2CLASS();
        grid.fileBytes = fileBytes;
        grid.readGrib2Members(1);

        float[] decoded = grid.DataValues[0];
        assertEquals(48f, decoded[48], 0.001f);
        assertEquals(49f, decoded[49], 0.001f);
        assertEquals(0f, decoded[50], 0.001f);
        assertEquals(1f, decoded[51], 0.001f);
    }
}

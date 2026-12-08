package grib2_solarchvision;

/**
 * Shared setup for grib2_solarchvision's unit tests.
 *
 * App's own instance-field initializers (gridYear, gridPalettes, and
 * several siblings - see App.java around line 7493) allocate arrays sized
 * directly off the four DATA_num* statics (DATA_numTimes, DATA_numLayers,
 * DATA_numLevels, DATA_numMembers), which default to -1 and are normally
 * only set inside App.setup(). Without setting them first, plain
 * "new App()" throws NegativeArraySizeException before a test even gets a
 * chance to call anything - this bit Grib2DecodeTest the first time it was
 * run for real (see run_test.sh's history). Every test class that
 * constructs an App needs this, so it lives here once instead of being
 * copy-pasted per test file.
 */
final class GribTestSupport {

  private GribTestSupport () {} // not instantiable - every member is static

  static void setMinimalDataDimensions () {
    App.DATA_numTimes = 1;
    App.DATA_numLayers = 1;
    App.DATA_numLevels = 1;
    App.DATA_numMembers = 1;
  }

  /** A lightweight App instance, safe to construct outside setup()/the GUI. */
  static App newApp () {
    setMinimalDataDimensions();
    return new App();
  }
}

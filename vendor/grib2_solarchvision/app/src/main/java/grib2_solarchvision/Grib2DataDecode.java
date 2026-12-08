package grib2_solarchvision;

// Dependency-free (no Processing/Guava/Unidata imports - see
// Grib2NumericCodec's own doc comment for why that matters).
//
// Pulled out of GRIB2CLASS's data-decode loops in App.java (4 call sites:
// the plain, JPEG2000, PNG and CCSDS decode paths), which all compute the
// same thing - a raw packed integer turned into a real value via GRIB2's
// standard "Y = (X * 2^E + R) / 10^D" formula (E = BinaryScaleFactor,
// D = DecimalScaleFactor, R = ReferenceValue) - but previously had zero
// direct test coverage: this is the actual numeric heart of GRIB2 decoding,
// and before this extraction it was only reachable indirectly, through a
// full Grib2DecodeTest run against a real GRIB2 message.
final class Grib2DataDecode {

  private Grib2DataDecode () {}

  // 2^binaryScaleFactor. binaryScaleFactor is a signed octet per the GRIB2
  // spec and is commonly negative (fractional BB) for finely-quantized
  // fields.
  static float binaryScale (int binaryScaleFactor) {
    return (float) Math.pow(2, binaryScaleFactor);
  }

  // 10^decimalScaleFactor. Also commonly negative.
  static float decimalScale (int decimalScaleFactor) {
    return (float) Math.pow(10, decimalScaleFactor);
  }

  // The GRIB2 Data Representation Template 5.0 simple-packing formula:
  // Y = (X * 2^E + R) / 10^D. The long overload covers the PNG/CCSDS call
  // sites (int/long packed values, which widen to long implicitly); the
  // float overload is needed separately because the plain (non-JPEG2000)
  // decode path's own "data" array is float[] (not int[]) - float to long
  // is a narrowing conversion in Java, so it does NOT implicitly widen
  // the other way, and passing it through the long overload would be a
  // compile error (caught by the real Gradle build in this repo, since
  // Processing's own PApplet/Guava/Unidata types aren't available to
  // compile App.java in this sandbox - see test/README.md's "No network
  // access right now" section).
  static float decodeValue (long rawValue, float BB, float DD, float RR) {
    return ((rawValue * BB) + RR) / DD;
  }

  static float decodeValue (float rawValue, float BB, float DD, float RR) {
    return ((rawValue * BB) + RR) / DD;
  }
}

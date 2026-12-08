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
  // Y = (X * 2^E + R) / 10^D. rawValue is long (not int) so this one
  // method covers every call site, including the CCSDS path (Template
  // 5.42), whose packed values can be up to 8 bytes wide and are read as
  // long to begin with.
  static float decodeValue (long rawValue, float BB, float DD, float RR) {
    return ((rawValue * BB) + RR) / DD;
  }
}

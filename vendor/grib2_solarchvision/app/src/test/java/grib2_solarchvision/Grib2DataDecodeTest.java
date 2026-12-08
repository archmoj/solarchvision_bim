package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

// Regression guard for Grib2DataDecode, which implements GRIB2's simple-
// packing decode formula Y = (X * 2^E + R) / 10^D. Before this extraction
// this formula was the actual numeric heart of GRIB2 decoding but had zero
// direct test coverage - only reachable indirectly through a full
// Grib2DecodeTest run against a real GRIB2 message. Expected values were
// independently computed (not hand-worked from the implementation) before
// writing this test.
class Grib2DataDecodeTest {

  @Test
  void binaryScale_zeroExponent_isOne () {
    assertEquals(1.0f, Grib2DataDecode.binaryScale(0), 0.0f);
  }

  @Test
  void binaryScale_negativeExponent_isFractional () {
    // 2^-3 = 1/8 = 0.125
    assertEquals(0.125f, Grib2DataDecode.binaryScale(-3), 0.0f);
  }

  @Test
  void binaryScale_positiveExponent () {
    assertEquals(1024.0f, Grib2DataDecode.binaryScale(10), 0.0f);
  }

  @Test
  void decimalScale_negativeExponent_isFractional () {
    // 10^-2 = 0.01
    assertEquals(0.01f, Grib2DataDecode.decimalScale(-2), 1e-9f);
  }

  @Test
  void decimalScale_positiveExponent () {
    assertEquals(100.0f, Grib2DataDecode.decimalScale(2), 0.0f);
  }

  @Test
  void decodeValue_typicalPackedValue () {
    // X=123, BB=2^0=1, RR=250, DD=10^1=10 -> (123*1+250)/10 = 37.3
    float BB = Grib2DataDecode.binaryScale(0);
    float DD = Grib2DataDecode.decimalScale(1);
    float RR = 250.0f;
    assertEquals(37.3f, Grib2DataDecode.decodeValue(123L, BB, DD, RR), 1e-5f);
  }

  @Test
  void decodeValue_zeroRawValue_isReferenceOverScale () {
    // X=0 -> RR/DD exactly, same as a raw "all-zero" packed point.
    float BB = Grib2DataDecode.binaryScale(3);
    float DD = Grib2DataDecode.decimalScale(2);
    float RR = 500.0f;
    assertEquals(5.0f, Grib2DataDecode.decodeValue(0L, BB, DD, RR), 1e-6f);
  }

  @Test
  void decodeValue_wideLongRawValue_matchesCcsdsPath () {
    // The CCSDS decode path (Template 5.42) can read up to 8-byte packed
    // values as long, unlike the other 3 decode paths which only ever pass
    // an int - make sure the formula still holds for a value that doesn't
    // fit in an int.
    float BB = Grib2DataDecode.binaryScale(-1);
    float DD = Grib2DataDecode.decimalScale(0);
    float RR = 0.0f;
    long big = 5_000_000_000L;
    assertEquals(2_500_000_000.0f, Grib2DataDecode.decodeValue(big, BB, DD, RR), 1.0f);
  }

  @Test
  void decodeValue_floatRawValue_matchesPlainDecodePath () {
    // The plain (non-JPEG2000) decode path's own "data" array is float[],
    // not int[]/long - a real Gradle build (which this offline fallback
    // can't exercise directly) caught a missing overload here: float
    // doesn't implicitly widen to long in Java, unlike int/long do. This
    // is the regression guard for that - same formula, same 37.3 result
    // as decodeValue_typicalPackedValue's long overload, confirming both
    // overloads agree.
    float BB = Grib2DataDecode.binaryScale(0);
    float DD = Grib2DataDecode.decimalScale(1);
    float RR = 250.0f;
    assertEquals(37.3f, Grib2DataDecode.decodeValue(123.0f, BB, DD, RR), 1e-5f);
  }
}

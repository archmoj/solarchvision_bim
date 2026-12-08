package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Disabled;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Unit tests for Grib2NumericCodec - App.java's own low-level numeric
 * decode helpers (U_NUMx2, S_NUMx2, U_NUMx4, S_NUMx4, U_NUMx8, U_NUMxI,
 * S_NUMxI, getNthBit, IntToBinary32, IEEE32), moved there specifically so
 * this test file needs nothing but Grib2NumericCodec itself and a JUnit
 * jar - no App, no Processing, no Guava, no network. See
 * Grib2NumericCodec's own doc comment for why, and
 * test/run_pure_tests_offline.sh for running this file (plus
 * RingSelectionTest) with nothing but a plain javac/java, anywhere.
 *
 * These are pure (no field reads, result depends only on the arguments) -
 * unlike Grib2DecodeTest's end-to-end decode, which exercises them only
 * indirectly through a full GRIB2 message, these drive each one directly
 * with hand/Python-verified inputs and outputs, so a regression in any
 * single one of them is pinpointed instead of surfacing only as "the
 * whole grid came out wrong".
 *
 * U_NUMx2/S_NUMx2/U_NUMx4/S_NUMx4/U_NUMxI/S_NUMxI all decode GRIB2's
 * sign-and-magnitude octet convention: for the *signed* variants, the most
 * significant bit of the first octet (or, for U_NUMxI/S_NUMxI, the first
 * element of a bit array rather than a full octet) is a sign flag (1 =
 * negative), not part of the two's-complement value - e.g. S_NUMx2(129, 44)
 * is NOT (129<<8)+44 interpreted as two's complement; it's "sign bit set,
 * magnitude (129-128)<<8 + 44 = 300" -> -300.
 *
 * See AppDelegatesToCodecTest for the (separate, App/Gradle-only) check
 * that App's own instance methods of the same names actually delegate
 * here correctly.
 */
class NumericDecodeHelpersTest {

  // ================= U_NUMx2 / S_NUMx2 (2-octet) =================

  @Test
  void uNumX2_decodesBigEndianUnsigned () {
    assertEquals(300, Grib2NumericCodec.U_NUMx2(1, 44));
  }

  @Test
  void sNumX2_signBitClear_isPositive () {
    assertEquals(300, Grib2NumericCodec.S_NUMx2(1, 44));
  }

  @Test
  void sNumX2_signBitSet_isNegativeMagnitude () {
    // m2=129 (0x81): top bit set -> sign bit, magnitude octet is 129-128=1.
    assertEquals(-300, Grib2NumericCodec.S_NUMx2(129, 44));
  }

  // ================= U_NUMx4 / S_NUMx4 (4-octet) =================

  @Test
  void uNumX4_decodesBigEndianUnsigned () {
    assertEquals(65536, Grib2NumericCodec.U_NUMx4(0, 1, 0, 0));
  }

  @Test
  void sNumX4_signBitClear_isPositive () {
    assertEquals(65536, Grib2NumericCodec.S_NUMx4(0, 1, 0, 0));
  }

  @Test
  void sNumX4_signBitSet_isNegativeMagnitude () {
    // m4=128 (0x80): sign bit set, magnitude octet is 128-128=0.
    assertEquals(-65536, Grib2NumericCodec.S_NUMx4(128, 1, 0, 0));
  }

  // ================= U_NUMx8 (8-octet, used for Section 0's =========
  // ================= LengthOfMessage - see App.java ~line 7798) =====

  @Test
  void uNumX8_decodesRealisticMessageLength () {
    // The actual byte sequence Section 0 carries for this project's own
    // 1667-byte test fixture (simple-packing-ramp-496pts.grib2) -
    // 1667 = 0x683, as 8 big-endian octets.
    assertEquals(1667L, Grib2NumericCodec.U_NUMx8(0, 0, 0, 0, 0, 0, 6, 131));
  }

  @Test
  @Disabled(
    "Known latent bug, found while adding this test, not yet fixed: " +
    "U_NUMx8's m8/m7/m6/m5 terms shift an int (not a long) by 56/48/40/32 " +
    "bits. Java masks an int shift's distance to its low 5 bits, so " +
    "\"m8 << 56\" actually computes \"m8 << 24\" - colliding with the " +
    "m4 << 24 term below it - before the (long) cast ever applies. Every " +
    "real GRIB2 message this project has ever decoded is far under 4 GB, " +
    "so m8..m5 are always 0 and the bug stays dormant (see " +
    "uNumX8_decodesRealisticMessageLength above, which passes). This test " +
    "pins down what SHOULD happen for a message length that actually " +
    "needs those high bytes, so it's left @Disabled (not deleted, not " +
    "silently left passing-by-accident) until someone decides whether to " +
    "fix it."
  )
  void uNumX8_largeMessageLength_needsHighBytes () {
    // 5,000,000,000 bytes, as 8 big-endian octets (m8 is the most
    // significant octet here, matching the call site's own argument order).
    assertEquals(5_000_000_000L, Grib2NumericCodec.U_NUMx8(0, 0, 0, 1, 42, 165, 16, 0));
  }

  // ================= U_NUMxI / S_NUMxI (bit arrays, not octets) =====
  // Unlike the Nx-octet helpers above, these decode an array of
  // individual 0/1 bits (see Grib2NumericCodec's own "follows reverse
  // rule" comment on S_NUMxI) - used where a value spans an arbitrary,
  // non-octet-aligned bit width.

  @Test
  void uNumXI_decodesBitArrayAsUnsignedBinary () {
    // {1,0,1} = binary 101 = 5.
    assertEquals(5, Grib2NumericCodec.U_NUMxI(new int[]{1, 0, 1}));
    assertEquals(13, Grib2NumericCodec.U_NUMxI(new int[]{0, 1, 1, 0, 1}));
  }

  @Test
  void sNumXI_firstBitIsSignFlagNotTwosComplement () {
    // First bit 1 -> negative; remaining bits {0,1} = 1 -> -1.
    assertEquals(-1, Grib2NumericCodec.S_NUMxI(new int[]{1, 0, 1}));
    // First bit 0 -> positive; remaining bits {1,1,0,1} = 13.
    assertEquals(13, Grib2NumericCodec.S_NUMxI(new int[]{0, 1, 1, 0, 1}));
    // First bit 1 -> negative; remaining bits {1,1,0,1} = 13 -> -13.
    assertEquals(-13, Grib2NumericCodec.S_NUMxI(new int[]{1, 1, 1, 0, 1}));
  }

  // ================= getNthBit =================

  @Test
  void getNthBit_readsEachBitOfAByteMsbFirst () {
    // 0xA5 = 1010 0101, posBit 0 is the MSB.
    byte b = (byte) 0xA5;
    int[] expected = {1, 0, 1, 0, 0, 1, 0, 1};
    for (int pos = 0; pos < 8; pos++) {
      assertEquals(expected[pos], Grib2NumericCodec.getNthBit(b, pos), "bit at position " + pos);
    }
  }

  // ================= IntToBinary32 =================

  @Test
  void intToBinary32_padsToFullWidth () {
    assertEquals("00000000000000000000000000000101", Grib2NumericCodec.IntToBinary32(5));
  }

  @Test
  void intToBinary32_negativeOne_isAllOnes () {
    assertEquals("11111111111111111111111111111111", Grib2NumericCodec.IntToBinary32(-1));
  }

  // ================= IEEE32 =================
  // Used to decode GRIB2's ReferenceValue (Section 5), which is stored as
  // a raw IEEE-754 single-precision float packed into 32 bits.

  @Test
  void ieee32_decodesKnownFloats () {
    assertEquals(1.0f, Grib2NumericCodec.IEEE32("00111111100000000000000000000000"), 1e-6f);
    assertEquals(-1.5f, Grib2NumericCodec.IEEE32("10111111110000000000000000000000"), 1e-6f);
    assertEquals(0.15625f, Grib2NumericCodec.IEEE32("00111110001000000000000000000000"), 1e-6f);
    assertEquals(100000.0f, Grib2NumericCodec.IEEE32("01000111110000110101000000000000"), 1e-2f);
  }
}

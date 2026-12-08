package grib2_solarchvision;

/**
 * Byte- and bit-level numeric decode helpers for GRIB2's own octet/bit-
 * array conventions - pulled out of App itself (see App.java's own
 * "NUMERIC DECODE - see Grib2NumericCodec" comment, right where these used
 * to be implemented directly) into their own small file with **no
 * Processing/Guava/Unidata/etc. imports** - nothing beyond java.lang.
 *
 * Why: these were already pure (no field reads, result depends only on
 * the arguments), but lived inside App.java, a ~12,000-line file that also
 * imports Processing's core, Guava, the Unidata grib jar, libaec-jna and
 * slf4j-simple - so compiling App.java at all needs that whole dependency
 * graph, even just to exercise one of these self-contained functions.
 * That makes them unusable for an offline/sandboxed test run (no Maven
 * Central/Gradle Plugin Portal/Unidata repo access) even though none of
 * that machinery is actually needed for the functions themselves. Moving
 * them here - a file with zero external imports - means this one file
 * (plus a JUnit stand-in; see test/fallback-junit/) can be compiled and
 * tested with nothing but a plain javac/java, anywhere, including inside
 * a sandboxed coding-agent session with no network access at all.
 *
 * App keeps a same-named, same-signature instance method for each of
 * these that just delegates here, so every existing call site inside
 * App.java/GRIB2CLASS (dozens of them - these are used throughout Section
 * 0/5/7 parsing) is unchanged. This is a pure move, not a behavior change
 * - see AppDelegatesToCodecTest, which spot-checks that App's wrappers
 * and this class agree.
 *
 * U_NUMx2/S_NUMx2/U_NUMx4/S_NUMx4/U_NUMxI/S_NUMxI decode GRIB2's sign-and-
 * magnitude octet convention: for the *signed* variants, the most
 * significant bit of the first octet (or, for U_NUMxI/S_NUMxI, the first
 * element of a bit array rather than a full octet) is a sign flag (1 =
 * negative), not part of a two's-complement value - e.g. S_NUMx2(129, 44)
 * is NOT (129<<8)+44 interpreted as two's complement; it's "sign bit set,
 * magnitude (129-128)<<8 + 44 = 300" -> -300.
 */
final class Grib2NumericCodec {

  private Grib2NumericCodec () {} // not instantiable - every member is static

  static int U_NUMx2 (int m2, int m1) {
    return ((m2 << 8) + m1);
  }

  static int S_NUMx2 (int m2, int m1) {
    long v = 0;

    if (m2 < 128) {
      v = (m2 << 8) + m1;
    }
    else {
      m2 -= 128;
      v = (m2 << 8) + m1;
      v *= -1;
    }

    return (int) v;
  }

  static int U_NUMx4 (int m4, int m3, int m2, int m1) {
    return ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
  }

  static int S_NUMx4 (int m4, int m3, int m2, int m1) {
    long v = 0;

    if (m4 < 128) {
      v = ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
    }
    else {
      m4 -= 128;
      v = ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
      v *= -1;
    }

    return (int) v;
  }

  // FIXED latent bug (see NumericDecodeHelpersTest's now-enabled
  // uNumX8_largeMessageLength_needsHighBytes, and its git history for the
  // original broken version): the original App.java code shifted each
  // argument while it was still an int - "m8 << 56" - before ever
  // widening to long. Java masks an int shift's distance to its low 5
  // bits, so that actually computed "m8 << 24", colliding with the
  // m4 << 24 term. Dormant for every real GRIB2 message this project has
  // ever decoded (all far under 4 GB, so m8..m5 were always 0 - see
  // uNumX8_decodesRealisticMessageLength, which passed even on the
  // broken version). Fixed by widening each argument to long BEFORE
  // shifting it, so the shift is a real 64-bit shift throughout; "|"
  // instead of "+" to combine the non-overlapping byte fields, which is
  // the idiomatic form for this and behaves identically here since no
  // two terms ever share a bit position.
  static long U_NUMx8 (int m8, int m7, int m6, int m5, int m4, int m3, int m2, int m1) {
    return (((long) m8) << 56) | (((long) m7) << 48) | (((long) m6) << 40) | (((long) m5) << 32)
         | (((long) m4) << 24) | (((long) m3) << 16) | (((long) m2) << 8) | ((long) m1);
  }

  // Unlike the Nx-octet helpers above, these decode an array of
  // individual 0/1 bits, not full octets - used where a value spans an
  // arbitrary, non-octet-aligned bit width. (Note the argument order:
  // m[0] is the most significant bit, same "reverse rule" as the
  // original App.java comment this was copied from.)
  static int U_NUMxI (int[] m) {
    long v = 0;

    for (int i = 0; i < m.length; i++) {
      v += m[i] << (m.length - 1 - i);
    }

    return (int) v;
  }

  static int S_NUMxI (int[] m) {
    long v = 0;
    int v_sign = 1;

    if (m[0] < 1) {
      v += m[0] << (m.length - 1);
    }
    else {
      v += (m[0] - 1) << (m.length - 1);
      v_sign = -1;
    }

    for (int i = 1; i < m.length; i++) {
      v += m[i] << (m.length - 1 - i);
    }

    v *= v_sign;

    return (int) v;
  }

  static int getNthBit (Byte valByte, int posBit) {
    int valInt = valByte >> (8 - (posBit + 1)) & 0x0001;

    return valInt;
  }

  static String IntToBinary32 (int n) {
    String s1 = Integer.toBinaryString(n);

    String s2 = "";
    for (int i = 0; i < 32 - s1.length(); i++) {
      s2 += "0";
    }
    for (int i = 0; i < s1.length(); i++) {
      s2 += s1.substring(i, i + 1);
    }

    return s2;
  }

  // Decodes GRIB2's ReferenceValue (Section 5), stored as a raw IEEE-754
  // single-precision float packed into 32 individual '0'/'1' characters.
  // The original App.java version called Processing's own pow(float,
  // float) (available there via App extends PApplet); that's just
  // (float) Math.pow(...) under the hood, which is exactly what's used
  // here - same result, no Processing dependency.
  static float IEEE32 (String s) {
    float v_sign = (float) Math.pow(-1, Integer.parseInt(s.substring(0, 1), 2));

    float v_exponent = Integer.parseInt(s.substring(1, 9), 2) - 127;

    float v_fraction = 0;
    for (int i = 0; i < 23; i++) {
      int q = Integer.parseInt(s.substring(9 + i, 10 + i), 2);
      v_fraction += q * (float) Math.pow(2, -(i + 1));
    }
    v_fraction += 1;

    return v_sign * v_fraction * (float) Math.pow(2, v_exponent);
  }
}

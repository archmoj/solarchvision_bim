package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;

// Regression guard for Grib2XmlUtil, which guards every piece of text
// placed into the exported XML. splitNameAndUnit's edge cases (no parens,
// an unmatched opening paren, a name that itself contains parens) were
// untested before this extraction - every case here was independently
// verified via a standalone javac/java run before this test was written.
class Grib2XmlUtilTest {

  @Test
  void xmlEscape_escapesAllFourSpecialCharacters () {
    assertEquals("A &amp; B &lt;tag&gt; &quot;quoted&quot;",
      Grib2XmlUtil.xmlEscape("A & B <tag> \"quoted\""));
  }

  @Test
  void xmlEscape_nullInput_returnsEmptyString () {
    assertEquals("", Grib2XmlUtil.xmlEscape(null));
  }

  @Test
  void xmlEscape_plainText_isUnchanged () {
    assertEquals("Temperature", Grib2XmlUtil.xmlEscape("Temperature"));
  }

  @Test
  void splitNameAndUnit_typicalNameUnit () {
    assertArrayEquals(new String[] { "Temperature", "C" },
      Grib2XmlUtil.splitNameAndUnit("Temperature(C)"));
  }

  @Test
  void splitNameAndUnit_noParens_wholeStringIsName () {
    assertArrayEquals(new String[] { "NoParens", "" },
      Grib2XmlUtil.splitNameAndUnit("NoParens"));
  }

  @Test
  void splitNameAndUnit_unmatchedOpenParen_wholeStringIsName () {
    // No trailing ")" - doesn't match the "Name(unit)" convention, so the
    // whole string is treated as the name rather than guessing.
    assertArrayEquals(new String[] { "Unmatched(Paren", "" },
      Grib2XmlUtil.splitNameAndUnit("Unmatched(Paren"));
  }

  @Test
  void splitNameAndUnit_nameItselfContainsParens_splitsOnTheLastOne () {
    assertArrayEquals(new String[] { "A(b)", "c" },
      Grib2XmlUtil.splitNameAndUnit("A(b)(c)"));
  }

  @Test
  void splitNameAndUnit_emptyString () {
    assertArrayEquals(new String[] { "", "" },
      Grib2XmlUtil.splitNameAndUnit(""));
  }

  @Test
  void splitNameAndUnit_onlyAUnit_emptyName () {
    assertArrayEquals(new String[] { "", "OnlyUnit" },
      Grib2XmlUtil.splitNameAndUnit("(OnlyUnit)"));
  }

  @Test
  void splitNameAndUnit_nullInput_treatedAsEmptyString () {
    assertArrayEquals(new String[] { "", "" },
      Grib2XmlUtil.splitNameAndUnit(null));
  }
}

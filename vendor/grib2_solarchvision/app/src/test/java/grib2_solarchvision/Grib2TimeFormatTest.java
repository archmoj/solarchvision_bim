package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

// Regression guard for Grib2TimeFormat.validTimeString's calendar
// arithmetic (month/year/leap-year/hour rollovers) - pulled out of
// App.java's own validTimeString/runTimeString, which previously had zero
// direct test coverage of this rollover math (only indirectly reachable
// through a full exportRunSamplesXML run). Every expected value here was
// independently verified via a standalone javac/java run against
// java.util.Calendar before this test was written - see this repo's
// Grib2TimeFormat.java doc comment.
class Grib2TimeFormatTest {

  @Test
  void formatYYYYMMDDHH_zeroPadsEachField () {
    assertEquals("2026010106", Grib2TimeFormat.formatYYYYMMDDHH(2026, 1, 1, 6));
  }

  @Test
  void validTimeString_noForecastHour_isModelRunStart () {
    assertEquals("2026061500", Grib2TimeFormat.validTimeString(2026, 6, 15, 0, 0));
  }

  @Test
  void validTimeString_hourRollover_pastMidnight () {
    // 18Z run + 10h = next day 04Z, not "18+10=28".
    assertEquals("2026061604", Grib2TimeFormat.validTimeString(2026, 6, 15, 18, 10));
  }

  @Test
  void validTimeString_yearRollover_dec31ToJan1 () {
    assertEquals("2026010106", Grib2TimeFormat.validTimeString(2025, 12, 31, 18, 12));
  }

  @Test
  void validTimeString_monthRollover_nonLeapFebToMar () {
    assertEquals("2025030112", Grib2TimeFormat.validTimeString(2025, 2, 28, 12, 24));
  }

  @Test
  void validTimeString_leapYear_feb28RollsToFeb29 () {
    // 2024 is a leap year: Feb 28 + 24h must land on Feb 29, not Mar 1.
    assertEquals("2024022912", Grib2TimeFormat.validTimeString(2024, 2, 28, 12, 24));
  }

  @Test
  void validTimeString_negativeForecastHour_rollsBackward () {
    assertEquals("2025123123", Grib2TimeFormat.validTimeString(2026, 1, 1, 0, -1));
  }
}

package grib2_solarchvision;

// Dependency-free (no Processing/Guava/Unidata imports - see
// Grib2NumericCodec's own doc comment for why that matters).
//
// Pulled out of App.java's xmlEscape and the name/unit-splitting logic
// inlined in buildParameterLegendXML. Both are small, but xmlEscape guards
// every piece of text that goes into the exported XML (parameter names,
// units, station names) and splitNameAndUnit has real edge cases (no
// parens at all, an unmatched opening paren, a name that itself contains
// parens) that were untested before this extraction - every case below was
// verified via a standalone javac/java run before this file was written.
final class Grib2XmlUtil {

  private Grib2XmlUtil () {}

  static String xmlEscape (String s) {
    if (s == null) return "";
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;");
  }

  // Splits the on-screen "Name(unit)" convention (e.g. "Temperature(C)")
  // back into { name, unit }. Falls back to { nameAndUnit, "" } whenever
  // there's no "(...)" suffix to split off - no opening paren at all, or
  // an opening paren that isn't matched by a closing one at the very end
  // of the string (the convention only recognizes a unit when the whole
  // remainder after the LAST '(' is "...)", so a name that itself
  // legitimately contains parens, e.g. "A(b)(c)", splits as name="A(b)",
  // unit="c" - the innermost/last parenthesized group wins).
  static String[] splitNameAndUnit (String nameAndUnit) {
    if (nameAndUnit == null) nameAndUnit = "";

    String name = nameAndUnit;
    String unit = "";
    int openParen = nameAndUnit.lastIndexOf('(');
    if ((openParen >= 0) && nameAndUnit.endsWith(")")) {
      name = nameAndUnit.substring(0, openParen);
      unit = nameAndUnit.substring(openParen + 1, nameAndUnit.length() - 1);
    }
    return new String[] { name, unit };
  }
}

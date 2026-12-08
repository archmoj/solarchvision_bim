package grib2_solarchvision;

// Dependency-free (no Processing/Guava/Unidata imports - see
// Grib2NumericCodec's own doc comment for why that matters).
//
// Pulled out of App.java's degree-based trig helpers (sin_ang/cos_ang/
// tan_ang/asin_ang/acos_ang/atan_ang/atan2_ang - thin wrappers Processing's
// own sin()/cos()/etc., which are themselves thin float wrappers over
// java.lang.Math) and its great-circle geodesy (dist_lon_lat,
// destinationPoint, bearingBetween). destinationPoint/bearingBetween are
// what actually place ring2's sample points and compute the XML
// "dist_angle" attribute - RingSelectionTest only ever checked ring point
// *counts*, never that a point lands at the right position/bearing, so
// this was a real coverage gap despite the earlier ring-selection
// extraction. Every value below was verified against independently-known
// results (half-angle sin/cos/tan identities, a known ~111.1 km-per-degree
// equatorial longitude spacing, and destinationPoint/bearingBetween being
// checked as inverses of each other) via a standalone javac/java run
// before this file was written - see Grib2GeodesyTest.
//
// Processing's sin(float)/cos(float)/etc. are exactly
// "(float) Math.sin(angle)" etc. (same translation already used for
// Grib2NumericCodec's IEEE32.pow()), and Processing's PI constant is
// exactly "(float) Math.PI" - so these are bit-for-bit equivalent to the
// original App.java versions, not just numerically close.
final class Grib2Geodesy {

  private Grib2Geodesy () {}

  private static final float PI_F = (float) Math.PI;

  // Mean Earth radius in km, matching App.java's own FLOAT_r_Earth_km
  // field (kept as a separate field there since it's also read directly,
  // outside these three geodesy functions, at several other call sites).
  static final float EARTH_RADIUS_KM = 6367.470f;

  static float sinAng (float a) {
    return (float) Math.sin(a * PI_F / 180);
  }

  static float cosAng (float a) {
    return (float) Math.cos(a * PI_F / 180);
  }

  static float tanAng (float a) {
    return (float) Math.tan(a * PI_F / 180);
  }

  static float asinAng (float a) {
    return (float) Math.asin(a) * 180 / PI_F;
  }

  static float acosAng (float a) {
    return (float) Math.acos(a) * 180 / PI_F;
  }

  static float atanAng (float a) {
    return (float) Math.atan(a) * 180 / PI_F;
  }

  static float atan2Ang (float a, float b) {
    return (float) Math.atan2(a, b) * 180 / PI_F;
  }

  // Great-circle distance in km (haversine formula).
  static float distLonLat (double lon1, double lat1, double lon2, double lat2) {
    float dLon = (float) (lon2 - lon1);
    float dLat = (float) (lat2 - lat1);
    float a = sinAng(dLon / 2.0f);
    float b = sinAng(dLat / 2.0f) * sinAng(dLat / 2.0f) + cosAng((float) lat1) * cosAng((float) lat2) * a * a;
    float d = 2 * (float) Math.atan2(Math.sqrt(b), Math.sqrt(1 - b)) * EARTH_RADIUS_KM;
    return d;
  }

  // The lon/lat reached by travelling distanceKm from (lon1, lat1) along
  // compass bearing bearingDeg, along a great circle.
  static float[] destinationPoint (float lon1, float lat1, float bearingDeg, float distanceKm) {
    float angularDistanceDeg = (distanceKm / EARTH_RADIUS_KM) * (180.0f / PI_F);
    float lat2 = asinAng(
      sinAng(lat1) * cosAng(angularDistanceDeg) +
      cosAng(lat1) * sinAng(angularDistanceDeg) * cosAng(bearingDeg)
    );
    float lon2 = lon1 + atan2Ang(
      sinAng(bearingDeg) * sinAng(angularDistanceDeg) * cosAng(lat1),
      cosAng(angularDistanceDeg) - sinAng(lat1) * sinAng(lat2)
    );
    return new float[] { lon2, lat2 };
  }

  // The compass bearing (0-360, 0 = north) from (lon1, lat1) toward
  // (lon2, lat2) - the geometric inverse of destinationPoint.
  static float bearingBetween (float lon1, float lat1, float lon2, float lat2) {
    float deltaLon = lon2 - lon1;
    float bearingDeg = atan2Ang(
      sinAng(deltaLon) * cosAng(lat2),
      cosAng(lat1) * sinAng(lat2) - sinAng(lat1) * cosAng(lat2) * cosAng(deltaLon)
    );
    return (bearingDeg + 360) % 360;
  }
}

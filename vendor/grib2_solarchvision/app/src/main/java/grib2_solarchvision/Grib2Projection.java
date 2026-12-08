package grib2_solarchvision;

// Dependency-free (no Processing/Guava/Unidata imports - see
// Grib2NumericCodec's own doc comment for why that matters).
//
// Pulled out of App.java's getLonLat(ix,iy) / getIxIy(lon,lat), the
// forward/inverse coordinate transforms for all 4 map projections this
// decoder supports (plain lat/lon, rotated lat/lon, polar stereographic,
// Lambert conformal - GRIB2 Template 3.0/3.1/3.20/3.30's own projection
// codes 0/1/20/30). These run for literally every rendered pixel and
// every XML point-sample lookup, but had zero direct test coverage before
// this extraction - only ever exercised indirectly, and only for
// whichever one projection type happened to be loaded in a given manual
// run or CI smoke-test domain.
//
// GridConfig bundles the ~18 grid-definition instance fields both
// directions read (gridTypeOfProjection, gridLa1/Lo1/La2/Lo2, gridNx/Ny,
// gridSouthLon/SouthLat/Rotation, gridLaD/LoV/Dx/Dy, gridScanX/ScanY/PCF,
// gridFirstLatIn/SecondLatIn) - same names as App.java's own fields,
// deliberately, so there's no ambiguity translating between them (see
// App's own getLonLat/getIxIy delegating wrappers).
//
// Each branch below is a mechanical, order-preserving translation of the
// original App.java code: this.gridXxx -> config.gridXxx, the trig/math
// helpers -> their Grib2Geodesy/Math equivalents (same translation
// already used and verified for Grib2Geodesy and Grib2NumericCodec's
// IEEE32), nothing reordered or simplified - floating point arithmetic
// isn't associative, so even an algebraically-equivalent rewrite could
// produce a different result in the last bit.
final class Grib2Projection {

  private Grib2Projection () {}

  static final int LATITUDE_LONGITUDE = 0;
  static final int ROTATED_LATITUDE_LONGITUDE = 1;
  static final int POLAR_STEREOGRAPHIC = 20;
  static final int LAMBERT_CONFORMAL = 30;

  static final class GridConfig {
    final int gridTypeOfProjection;
    final float gridLa1, gridLo1, gridLa2, gridLo2;
    final int gridNx, gridNy;
    final float gridSouthLon, gridSouthLat, gridRotation;
    final float gridLaD, gridLoV, gridDx, gridDy;
    final int gridScanX, gridScanY, gridPCF;
    final float gridFirstLatIn, gridSecondLatIn;

    GridConfig (
      int gridTypeOfProjection,
      float gridLa1, float gridLo1, float gridLa2, float gridLo2,
      int gridNx, int gridNy,
      float gridSouthLon, float gridSouthLat, float gridRotation,
      float gridLaD, float gridLoV, float gridDx, float gridDy,
      int gridScanX, int gridScanY, int gridPCF,
      float gridFirstLatIn, float gridSecondLatIn
    ) {
      this.gridTypeOfProjection = gridTypeOfProjection;
      this.gridLa1 = gridLa1;
      this.gridLo1 = gridLo1;
      this.gridLa2 = gridLa2;
      this.gridLo2 = gridLo2;
      this.gridNx = gridNx;
      this.gridNy = gridNy;
      this.gridSouthLon = gridSouthLon;
      this.gridSouthLat = gridSouthLat;
      this.gridRotation = gridRotation;
      this.gridLaD = gridLaD;
      this.gridLoV = gridLoV;
      this.gridDx = gridDx;
      this.gridDy = gridDy;
      this.gridScanX = gridScanX;
      this.gridScanY = gridScanY;
      this.gridPCF = gridPCF;
      this.gridFirstLatIn = gridFirstLatIn;
      this.gridSecondLatIn = gridSecondLatIn;
    }
  }

  private static float sin (float a) { return Grib2Geodesy.sinAng(a); }
  private static float cos (float a) { return Grib2Geodesy.cosAng(a); }
  private static float tan (float a) { return Grib2Geodesy.tanAng(a); }
  private static float asin (float a) { return Grib2Geodesy.asinAng(a); }
  private static float atan2 (float a, float b) { return Grib2Geodesy.atan2Ang(a, b); }
  private static float abs (float n) { return (n < 0) ? -n : n; }
  private static float sqrt (float n) { return (float) Math.sqrt(n); }
  private static float log (float n) { return (float) Math.log(n); }
  private static float pow (float n, float e) { return (float) Math.pow(n, e); }

  static float[] getLonLat (float ix, float iy, GridConfig g) {
    float lon = 0;
    float lat = 0;

    if (g.gridTypeOfProjection == LATITUDE_LONGITUDE) {

      float lat1 = g.gridLa1;
      float lon1 = g.gridLo1;

      float lat2 = g.gridLa2;
      float lon2 = g.gridLo2;

      lon = ix * (lon2 - lon1) / g.gridNx + lon1;
      lat = iy * (lat2 - lat1) / g.gridNy + lat1;
    }

    if (g.gridTypeOfProjection == ROTATED_LATITUDE_LONGITUDE) {

      float lat1 = g.gridLa1;
      float lon1 = g.gridLo1;

      float lat2 = g.gridLa2;
      float lon2 = g.gridLo2;

      lon = ix * (lon2 - lon1) / g.gridNx + lon1;
      lat = iy * (lat2 - lat1) / g.gridNy + lat1;

      float t1 = 90 - g.gridSouthLon;
      float t2 = -g.gridSouthLat - 90;
      float t3 = g.gridRotation - 90;

      float x = cos(lat) * cos(lon);
      float y = cos(lat) * sin(lon);
      float z = sin(lat);

      float t;

      t = -t3;
      {
        float tmp_x = x * cos(t) - y * sin(t);
        float tmp_y = y * cos(t) + x * sin(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = -t2;
      {
        float tmp_y = y * cos(t) - z * sin(t);
        float tmp_z = z * cos(t) + y * sin(t);
        float tmp_x = x;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = -t1;
      {
        float tmp_x = x * cos(t) - y * sin(t);
        float tmp_y = y * cos(t) + x * sin(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      lat = asin(z);
      lon = atan2(y, x);

      if (lon < lon1) lon += 360;
      else if (lon > lon2) lon -= 360;

    }

    if (g.gridTypeOfProjection == POLAR_STEREOGRAPHIC) {

      float Lat1 = g.gridLa1;
      float Lon1 = g.gridLo1;

      float LatD = g.gridLaD;
      float LonV = g.gridLoV;

      float dx = g.gridDx;
      float dy = g.gridDy;

      if (g.gridScanX == 0) dx = -dx;
      if (g.gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (g.gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float de = (1.0f + sin(abs(LatD))) * Grib2Geodesy.EARTH_RADIUS_KM;
      float dr = de * cos(Lat1) / (1 + h * sin(Lat1));

      float xp = -h * (sin(Lon1 - LonV)) * dr / dx;
      float yp = (cos(Lon1 - LonV)) * dr / dy;

      float de2 = de * de;

      float di = (ix - xp) * dx;
      float dj = (-iy - yp) * dy;
      float dr2 = di * di + dj * dj;

      lat = h * asin((de2 - dr2) / (de2 + dr2));
      lon = LonV + h * atan2(di, -dj);

      lon = (lon + 360) % 360;
      if (lon > 180) lon -= 360;
    }

    if (g.gridTypeOfProjection == LAMBERT_CONFORMAL) {

      float Lat1 = g.gridLa1;
      float Lon1 = g.gridLo1;

      float LatD = g.gridLaD;
      float LonV = g.gridLoV;

      float dx = g.gridDx;
      float dy = g.gridDy;

      if (g.gridScanX == 0) dx = -dx;
      if (g.gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (g.gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float latin1r = g.gridFirstLatIn;
      float latin2r = g.gridSecondLatIn;

      float n = 0;
      if (abs(latin1r - latin2r) < 0.000000001f) {
        n = sin(latin1r);
      }
      else {
        n = log(cos(latin1r) / cos(latin2r)) / log(tan(45 + 0.5f * latin2r) / tan(45 + 0.5f * latin1r));
      }

      float f = (cos(latin1r) * pow(tan(45 + 0.5f * latin1r), n)) / n;

      float rho_ooo = Grib2Geodesy.EARTH_RADIUS_KM * f * pow(tan(45 + 0.5f * Lat1), -n);
      float rho_ref = Grib2Geodesy.EARTH_RADIUS_KM * f * pow(tan(45 + 0.5f * LatD), -n);

      float d_lon = Lon1 - LonV;

      float theta_ooo = n * d_lon;

      float startx = rho_ooo * sin(theta_ooo);
      float starty = rho_ref - rho_ooo * cos(theta_ooo);

      float y = starty - iy * dy;
      float tmp = rho_ref - y;

      float x = startx + ix * dx;
      float theta_new = atan2(x, tmp);
      float rho_new = sqrt(x * x + tmp * tmp);
      if (n < 0) rho_new *= -1;

      lat = 2.0f * Grib2Geodesy.atanAng(pow(Grib2Geodesy.EARTH_RADIUS_KM * f / rho_new, 1.0f / n)) - 90;
      lon = LonV + theta_new / n;

      lon = (lon + 360) % 360;
      if (lon > 180) lon -= 360;
    }

    return new float[] { lon, lat };
  }

  static float[] getIxIy (float lon, float lat, GridConfig g) {
    float ix = 0;
    float iy = 0;

    if (g.gridTypeOfProjection == LATITUDE_LONGITUDE) {

      float lat1 = g.gridLa1;
      float lon1 = g.gridLo1;

      float lat2 = g.gridLa2;
      float lon2 = g.gridLo2;

      // to work with something like GEPS
      if (lon2 > 180) {
        if (lon < 0) lon += 360;
      }

      ix = (lon - lon1) * g.gridNx / (lon2 - lon1);
      iy = (lat - lat1) * g.gridNy / (lat2 - lat1);
    }

    if (g.gridTypeOfProjection == ROTATED_LATITUDE_LONGITUDE) {

      float lat1 = g.gridLa1;
      float lon1 = g.gridLo1;

      float lat2 = g.gridLa2;
      float lon2 = g.gridLo2;

      float t1 = 90 - g.gridSouthLon;
      float t2 = -g.gridSouthLat - 90;
      float t3 = g.gridRotation - 90;

      float x = cos(lat) * cos(lon);
      float y = cos(lat) * sin(lon);
      float z = sin(lat);

      float t;

      t = t1;
      {
        float tmp_x = x * cos(t) - y * sin(t);
        float tmp_y = y * cos(t) + x * sin(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = t2;
      {
        float tmp_y = y * cos(t) - z * sin(t);
        float tmp_z = z * cos(t) + y * sin(t);
        float tmp_x = x;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = t3;
      {
        float tmp_x = x * cos(t) - y * sin(t);
        float tmp_y = y * cos(t) + x * sin(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      lat = asin(z);
      lon = atan2(y, x);

      if (lon < lon1) lon += 360;
      else if (lon > lon2) lon -= 360;

      ix = (lon - lon1) * g.gridNx / (lon2 - lon1);
      iy = (lat - lat1) * g.gridNy / (lat2 - lat1);
    }

    if (g.gridTypeOfProjection == POLAR_STEREOGRAPHIC) {

      float Lat1 = g.gridLa1;
      float Lon1 = g.gridLo1;

      float LatD = g.gridLaD;
      float LonV = g.gridLoV;

      float h = 1.0f;
      if (g.gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float dx = g.gridDx;
      float dy = g.gridDy;

      if (g.gridScanX == 0) dx = -dx;
      if (g.gridScanY == 0) dy = -dy;

      float de = (1.0f + sin(abs(LatD))) * Grib2Geodesy.EARTH_RADIUS_KM;
      float dr = de * cos(Lat1) / (1 + h * sin(Lat1));

      float xp = -h * (sin(Lon1 - LonV)) * dr / dx;
      float yp = (cos(Lon1 - LonV)) * dr / dy;

      float de2 = de * de;

      float M = sin(lat / h);
      float dr2 = de2 * (1 - M) / (1 + M);

      float N = tan((lon - LonV) / h);
      float dj = -pow(dr2 / (N * N + 1), 0.5f);

      float LonQ = (lon + 180) % 360;

      if ((LonQ - LonV > -90) && (LonQ - LonV < 90)) dj *= -1;

      float di = N * (-dj);

      ix = (di / dx) + xp;
      iy = -((dj / dy) + yp);
    }

    if (g.gridTypeOfProjection == LAMBERT_CONFORMAL) {

      float Lat1 = g.gridLa1;
      float Lon1 = g.gridLo1;

      float LatD = g.gridLaD;
      float LonV = g.gridLoV;

      float dx = g.gridDx;
      float dy = g.gridDy;

      if (g.gridScanX == 0) dx = -dx;
      if (g.gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (g.gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float latin1r = g.gridFirstLatIn;
      float latin2r = g.gridSecondLatIn;

      float n = 0;
      if (abs(latin1r - latin2r) < 0.000000001f) {
        n = sin(latin1r);
      }
      else {
        n = log(cos(latin1r) / cos(latin2r)) / log(tan(45 + 0.5f * latin2r) / tan(45 + 0.5f * latin1r));
      }

      float f = (cos(latin1r) * pow(tan(45 + 0.5f * latin1r), n)) / n;

      float rho_ooo = Grib2Geodesy.EARTH_RADIUS_KM * f * pow(tan(45 + 0.5f * Lat1), -n);
      float rho_ref = Grib2Geodesy.EARTH_RADIUS_KM * f * pow(tan(45 + 0.5f * LatD), -n);

      float d_lon = Lon1 - LonV;

      float theta_ooo = n * d_lon;

      float startx = rho_ooo * sin(theta_ooo);
      float starty = rho_ref - rho_ooo * cos(theta_ooo);

      // FLAGGED, NOT FIXED (see Grib2ProjectionTest's own
      // lambert_roundTrip_DOCUMENTS_A_LATENT_BUG, left @Disabled): the
      // original App.java author already marked this exact line
      // suspicious with a "// <<<<<<<<<<" comment, kept verbatim below.
      // Round-trip testing (getIxIy(getLonLat(ix,iy)) should recover
      // (ix,iy), the same property verified for destinationPoint/
      // bearingBetween in Grib2Geodesy) confirms it: for realistic
      // Lambert-conformal grid parameters (CONUS-like, LonV negative;
      // also reproduced with LonV positive), this line sends lon into a
      // range [180,540) rather than normalizing it - and since n (the
      // cone constant) is not an integer, n*(lon-LonV) is NOT periodic
      // in 360-degree shifts of lon the way sin_ang/cos_ang/tan_ang's
      // inputs are, so this does not just "wrap the angle" the way a
      // plain "% 360" normalization would - it produces a different
      // theta_new than getLonLat's forward transform used to place that
      // same point, and the round trip comes back wildly wrong (hundreds
      // of grid cells off, not a rounding-sized error - removing this
      // line entirely made every tested round-trip match to within
      // 1e-3 grid cells). Left exactly as in the original App.java
      // pending an explicit decision on the fix, per this project's
      // convention of flagging rather than silently changing production
      // behavior - see this file's own git history / the tar this
      // shipped in for the before/after.
      lon = (lon + 180) % 360 + 180; // <<<<<<<<<<

      float theta_new = n * (lon - LonV);

      float rho_new = Grib2Geodesy.EARTH_RADIUS_KM * f / pow(tan(0.5f * (lat + 90)), n);

      if (n < 0) rho_new *= -1;

      float tmp = rho_new * cos(theta_new);

      float x = tmp * tan(theta_new);

      ix = (x - startx) / dx;

      float y = rho_ref - tmp;

      iy = -(y - starty) / dy;
    }

    return new float[] { ix, iy };
  }
}

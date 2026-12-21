class Functions {

  final static String CLASS_STAMP = "function";

  final float EPSILON_DIRECTION = 0.001; // to detect parallels.
  final float EPSILON_POSITION = 0.0001; // to detect intersections i.e. in the world coordinate.

  float asin_ang (float a) {
    return ((asin(a)) * 180/PI);
  }

  float acos_ang (float a) {
    return ((acos(a)) * 180/PI);
  }

  float atan_ang (float a) {
    return ((atan(a)) * 180/PI);
  }

  float atan2_ang (float a, float b) {
    return ((atan2(a, b)) * 180/PI);
  }

  float sin_ang (float a) {
    return sin(a * PI / 180);
  }

  float cos_ang (float a) {
    return cos(a * PI / 180);
  }

  float tan_ang (float a) {
    return tan(a * PI / 180);
  }

  float roundTo (float a, float b) {
    float bb = 1.0 * b;
    float a_floor = floor(a / bb) * bb;
    float a_ceil = ceil(a / bb) * bb;
    float c;
    if ((a - a_floor) > (a_ceil - a)) {
      c = a_ceil;
    } else {
      c = a_floor;
    }
    return c;
  }

  // double counterpart of roundTo (above) - same floor/ceil-and-pick-
  // nearest logic, just without the float narrowing, for the one place
  // that needs to round a double (lat/lon) without losing precision
  // below float's ~7-significant-digit resolution first (uiRollout.
  // pde's SpinnerDouble, valueModifier.pde's Location Latitude/
  // Longitude). Math.floor/Math.ceil (not Processing's floor()/ceil(),
  // which take and return float) keep everything in double throughout.
  double roundTo (double a, double b) {
    double a_floor = Math.floor(a / b) * b;
    double a_ceil = Math.ceil(a / b) * b;
    double c;
    if ((a - a_floor) > (a_ceil - a)) {
      c = a_ceil;
    } else {
      c = a_floor;
    }
    return c;
  }

  float[] convert_lonlat2XY (double lon0, double lat0, double lon, double lat) {
    double du = ((lon - lon0) / 180.0) * (PI * DOUBLE_r_Earth);
    double dv = ((lat - lat0) / 180.0) * (PI * DOUBLE_r_Earth);
    float x = (float) du * this.cos_ang((float) lat);
    float y = (float) dv;
    float[] XY = {x, y};
    return XY;
  }

  // The exact inverse of convert_lonlat2XY() above - this app's own
  // local (x, y) meters, around the same (lon0, lat0) site location,
  // back to (lon, lat). Used by every GIS *exporter* (exportGeojson.pde
  // and whatever else is built on it) the same way convert_lonlat2XY()
  // itself is already used by every GIS *importer* (geojsonLonLatAltToXYZ(),
  // importGeojson.pde) - kept right beside it for the same reason.
  //
  // Solving convert_lonlat2XY() for (lon, lat) given (x, y): dv (=y)
  // depends only on lat, so lat is recovered first; du (=x / cos(lat))
  // then needs that already-recovered lat's own cosine, not lat0's -
  // exactly mirroring the forward formula's own this.cos_ang((float) lat)
  // (the destination point's latitude, not the origin's). cos(lat) is
  // never exactly zero for any real building/site latitude, but is
  // guarded anyway (falling back to lon0, rather than dividing by zero)
  // for the degenerate case of a site placed exactly at a pole.
  float[] convert_XY2lonlat (double lon0, double lat0, double x, double y) {
    double lat = lat0 + (y * 180.0) / (PI * DOUBLE_r_Earth);
    double cosLat = this.cos_ang((float) lat);
    double lon = lon0;
    if (Math.abs(cosLat) > 0.0000001) {
      double du = x / cosLat;
      lon = lon0 + (du * 180.0) / (PI * DOUBLE_r_Earth);
    }
    float[] lonLat = {(float) lon, (float) lat};
    return lonLat;
  }

  float lon_lat_dist (double lon1, double lat1, double lon2, double lat2) {
    float dLon = (float) (lon2 - lon1);
    float dLat = (float) (lat2 - lat1);
    float a = this.sin_ang(dLon / 2.0);
    float sinHalfDLat = this.sin_ang(dLat / 2.0);
    float b = sinHalfDLat * sinHalfDLat +
              this.cos_ang((float) lat1) * this.cos_ang((float) lat2) * a * a;
    return 2 * atan2(sqrt(b), sqrt(1 - b)) * FLOAT_r_Earth;
  }

  float[] vec_scale (float[] a, float b) {
    float[] d = new float[a.length];
    for (int i = a.length - 1; i > -1; --i) {
      d[i] = b * a[i];
    }
    return d;
  }

  float[] vec3_scale (float[] a, float b) {
    float[] d = {b * a[0], b * a[1], b * a[2]};
    return d;
  }

  float[] vec_sum (float[] a, float[] b) {
    float[] d = new float[a.length];
    for (int i = a.length - 1; i > -1; --i) {
      d[i] = b[i] + a[i];
    }
    return d;
  }

  float[] vec3_sum (float[] a, float[] b) {
    float[] d = {b[0] + a[0], b[1] + a[1], b[2] + a[2]};
    return d;
  }

  float[] vec_diff (float[] a, float[] b) {
    float[] d = new float[a.length];
    for (int i = a.length - 1; i > -1; --i) {
      d[i] = b[i] - a[i];
    }
    return d;
  }

  float[] vec3_diff (float[] a, float[] b) {
    float[] d = {b[0] - a[0], b[1] - a[1], b[2] - a[2]};
    return d;
  }

  float vec_dist (float[] a, float[] b) {
    return this.vec_mag(this.vec_diff(a, b));
  }

  float vec3_dist (float[] a, float[] b) {
    return this.vec3_mag(this.vec3_diff(a, b));
  }

  float vec_mag (float[] a) {
    float d = 0;
    for (int i = a.length - 1; i > -1 ; --i) {
      d += a[i] * a[i];
    }
    return sqrt(d);
  }

  float vec3_mag (float[] a) {
    return sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
  }

  float[] vec_unit (float[] a) {
    float d = this.vec_mag(a);
    float[] b = new float[a.length];
    if (d != 0) {
      float invD = 1.0 / d;
      for (int i = a.length - 1; i > -1; --i) {
        b[i] = a[i] * invD;
      }
    }
    return b;
  }

  float[] vec3_unit (float[] a) {
    float d = this.vec3_mag(a);
    float[] b = new float[3];
    if (d != 0) {
      float invD = 1.0 / d;
      for (int i = 0; i < 3; i++) {
        b[i] = a[i] * invD;
      }
    }
    return b;
  }

  float vec_dot (float[] a, float b[]) {
    float d = 0;
    for (int i = a.length - 1; i > -1; --i) {
      d += a[i] * b[i];
    }
    return d;
  }

  float vec2_dot (float x1, float y1, float x2, float y2) {
    return x1 * x2 + y1 * y2;
  }

  float vec3_dot (float[] a, float b[]) {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  }

  float[] vec3_cross (float[] a, float b[]) {
    float[] c = new float [3];
    c[0] = a[1] * b[2] - a[2] * b[1];
    c[1] = a[2] * b[0] - a[0] * b[2];
    c[2] = a[0] * b[1] - a[1] * b[0];
    return c;
  }

  float[] centroid (float[][] a) {
    float[] b = new float[a[0].length];
    for (int i = 0; i < a.length; i++) {
      for (int j = 0; j < b.length; j++) {
        b[j] += a[i][j];
      }
    }
    float invN = 1.0 / float(a.length);
    for (int j = 0; j < b.length; j++) {
      b[j] *= invN;
    }
    return b;
  }

  float bilinear (float f_00, float f_10, float f_11, float f_01, float x, float y) {
    float f_xy = f_00 * (1 - x) * (1 - y) + f_10 * x * (1 - y) + f_01 * (1 - x) * y + f_11 * x * y;
    return f_xy;
  }

  boolean isInside_Triangle (float[] P, float[] A, float[] B, float[] C) {
    return isInside_Triangle(P[0], P[1], P[2], A[0], A[1], A[2], B[0], B[1], B[2], C[0], C[1], C[2]);
  }

  // Same test, raw coordinates instead of float[3] args - lets a hot
  // caller (testFaceHit() below, called for every candidate face every
  // grid-walk step of every ray cast - see isIntersectedFaces.pde's own
  // comment on that volume) skip wrapping each point in a throwaway
  // array just to call this, when it already has the coordinates as
  // plain floats. The float[]-array overload above is unchanged and
  // still what every other caller (faces.pde, polylines.pde, select3D.pde,
  // land3D.pde) uses, since none of them are in a per-candidate-face loop
  // like this one.
  boolean isInside_Triangle (
    float Px, float Py, float Pz,
    float Ax, float Ay, float Az,
    float Bx, float By, float Bz,
    float Cx, float Cy, float Cz
  ) {
    float pX = Px - Cx;
    float pY = Py - Cy;
    float pZ = Pz - Cz;
    float aX = Ax - Cx;
    float aY = Ay - Cy;
    float aZ = Az - Cz;
    float bX = Bx - Cx;
    float bY = By - Cy;
    float bZ = Bz - Cz;
    float AA = aX * aX + aY * aY + aZ * aZ; // this.vec3_dot(a, a);
    float AB = aX * bX + aY * bY + aZ * bZ; // this.vec3_dot(a, b);
    float AP = aX * pX + aY * pY + aZ * pZ; // this.vec3_dot(a, p);
    float BB = bX * bX + bY * bY + bZ * bZ; // this.vec3_dot(b, b);
    float BP = bX * pX + bY * pY + bZ * pZ; // this.vec3_dot(b, p);
    float r = (AA * BB - AB * AB); if (r == 0.0) return false;
    float u = (BB * AP - AB * BP) / r;
    float v = (AA * BP - AB * AP) / r;
    return ((u >= 0) && (v >= 0) && (u + v <= 1));
  }

  boolean isInside_Rectangle (float[] P, float[] A, float[] O, float[] B) { // good for rectangular surfaces namely for selecting allModel2Ds, etc.
    float pX = P[0] - O[0];
    float pY = P[1] - O[1];
    float pZ = P[2] - O[2];
    float aX = A[0] - O[0];
    float aY = A[1] - O[1];
    float aZ = A[2] - O[2];
    float bX = B[0] - O[0];
    float bY = B[1] - O[1];
    float bZ = B[2] - O[2];
    float AA = aX * aX + aY * aY + aZ * aZ; // this.vec3_dot(a, a);
    float AB = aX * bX + aY * bY + aZ * bZ; // this.vec3_dot(a, b);
    float AP = aX * pX + aY * pY + aZ * pZ; // this.vec3_dot(a, p);
    float BB = bX * bX + bY * bY + bZ * bZ; // this.vec3_dot(b, b);
    float BP = bX * pX + bY * pY + bZ * pZ; // this.vec3_dot(b, p);
    float r = (AA * BB - AB * AB); if (r == 0.0) return false;
    float u = (BB * AP - AB * BP) / r;
    float v = (AA * BP - AB * AP) / r;
    return ((u >= 0) && (v >= 0) && (u <= 1) && (v <= 1));
  }

  float[] uvInside_Rectangle (float[] P, float[] A, float[] O, float[] B) { // copy of the function above but it returns u and v
    float pX = P[0] - O[0];
    float pY = P[1] - O[1];
    float pZ = P[2] - O[2];
    float aX = A[0] - O[0];
    float aY = A[1] - O[1];
    float aZ = A[2] - O[2];
    float bX = B[0] - O[0];
    float bY = B[1] - O[1];
    float bZ = B[2] - O[2];
    float AA = aX * aX + aY * aY + aZ * aZ; // this.vec3_dot(a, a);
    float AB = aX * bX + aY * bY + aZ * bZ; // this.vec3_dot(a, b);
    float AP = aX * pX + aY * pY + aZ * pZ; // this.vec3_dot(a, p);
    float BB = bX * bX + bY * bY + bZ * bZ; // this.vec3_dot(b, b);
    float BP = bX * pX + bY * pY + bZ * pZ; // this.vec3_dot(b, p);
    float[] result = {0, 0};
    float r = (AA * BB - AB * AB); if (r == 0.0) return result;
    float u = (BB * AP - AB * BP) / r;
    float v = (AA * BP - AB * AP) / r;
    result[0] = u;
    result[1] = v;
    return result;
  }

  float[][] getSubFace (float[][] base_Vertices, int tessellation, int n) {
    float[][] return_vertices = {
    };
    int totalNumberOfSubs = 1;
    if (tessellation > 0) totalNumberOfSubs = base_Vertices.length * (1 << (2 * (tessellation - 1)));

    if ((tessellation <= 0) || (n < 0) || (n >= totalNumberOfSubs)) {
      return_vertices = new float [base_Vertices.length][3];
      for (int j = 0; j < base_Vertices.length; j++) {
        return_vertices[j] = base_Vertices[j];
      }
    } else {
      return_vertices = new float [4][3];
      int div = base_Vertices.length;
      int the_first = n % div;
      int the_next = (the_first + 1) % div;
      int the_previous = (the_first + div - 1) % div;
      float[] A = {
        0, 0, 0
      };
      float[] B = {
        0, 0, 0
      };
      float[] C = {
        0, 0, 0
      };
      float[] D = {
        0, 0, 0
      };
      float invDiv = 1.0 / div;
      for (int i = 0; i < 3; i++) {
        A[i] = base_Vertices[the_first][i];
        B[i] = 0.5 * (A[i] + base_Vertices[the_next][i]);
        D[i] = 0.5 * (A[i] + base_Vertices[the_previous][i]);
        for (int j = 0; j < base_Vertices.length; j++) {
          C[i] += base_Vertices[j][i] * invDiv;
        }
      }

      if (tessellation == 1) {
        return_vertices[0] = A;
        return_vertices[1] = B;
        return_vertices[2] = C;
        return_vertices[3] = D;
      } else {
        int section = n / div;
        int res = 1 << (tessellation - 1);
        int u = section / res;
        int v = section % res;
        float invRes = 1.0 / res;
        float x1 = u * invRes;
        float y1 = v * invRes;
        float x2 = (u + 1) * invRes;
        float y2 = (v + 1) * invRes;
        float[] P0 = {
          0, 0, 0
        };
        float[] P1 = {
          0, 0, 0
        };
        float[] P2 = {
          0, 0, 0
        };
        float[] P3 = {
          0, 0, 0
        };
        for (int i = 0; i < 3; i++) {
          P0[i] = this.bilinear(A[i], B[i], C[i], D[i], x1, y1);
          P1[i] = this.bilinear(A[i], B[i], C[i], D[i], x2, y1);
          P2[i] = this.bilinear(A[i], B[i], C[i], D[i], x2, y2);
          P3[i] = this.bilinear(A[i], B[i], C[i], D[i], x1, y2);
        }
        //return_vertices[0] = P0;
        //return_vertices[1] = P1;
        //return_vertices[2] = P2;
        //return_vertices[3] = P3;
        //to rotate tri-grid cells:
        int d = ((u % 2) + ((v + 1) % 2)) % 2;
        if (d == 0) {
          return_vertices[0] = P0;
          return_vertices[1] = P1;
          return_vertices[2] = P2;
          return_vertices[3] = P3;
        } else {
          return_vertices[0] = P1;
          return_vertices[1] = P2;
          return_vertices[2] = P3;
          return_vertices[3] = P0;
        }
      }
    }
    return return_vertices;
  }

  boolean is_zero (float val) {
    return (abs(val) < this.EPSILON_POSITION);
  }

  boolean is_zero (float val, float tolerance) {
    return (abs(val) < tolerance);
  }

  boolean arePointsClose(float[] point1, float[] point2) {
    float dx = point2[0] - point1[0];
    float dy = point2[1] - point1[1];
    float dz = point2[2] - point1[2];
    float tol = this.EPSILON_POSITION;
    return (dx * dx + dy * dy + dz * dz) < (tol * tol);
  }

  boolean are3PointsIn1Line(float[] point1, float[] point2, float[] point3) {
    return this.is_zero(1.0 - abs(this.vec3_dot(
      this.vec3_unit(this.vec3_diff(point1, point2)),
      this.vec3_unit(this.vec3_diff(point2, point3)))), this.EPSILON_DIRECTION);
  }

  float[] calculateTriangleNormal(float[] point1, float[] point2, float[] point3) {
    return this.vec3_unit(this.vec3_cross(
      this.vec3_diff(point1, point2),
      this.vec3_diff(point2, point3)));
  }

  float[] calculatePolygonNormal(float[][] polygonVertices) {
    float[] polygonNormal = {0, 0, 0};
    int n = polygonVertices.length;
    for (int i = 0; i < n; i++) {
      int i1 = (i + 1) % n;
      int i2 = (i + 2) % n;
      if (false == are3PointsIn1Line(
        polygonVertices[i],
        polygonVertices[i1],
        polygonVertices[i2]
      )) {
        polygonNormal = calculateTriangleNormal(
          polygonVertices[i],
          polygonVertices[i1],
          polygonVertices[i2]
        );
        break;
      }
    }
    return polygonNormal;
  }

  float[][] cleanShape_removeDuplicateVertices (float[][] vertices_IN) {
    int n = vertices_IN.length;
    float[][] buffer = new float[n][];
    int count = 0;
    for (int i = 0; i < n; i++) {
      int prev_i = (i - 1 + n) % n;
      if (false == this.is_zero(this.vec3_mag(this.vec3_diff(vertices_IN[i], vertices_IN[prev_i])), 0.001)) { // i.e. 1mm tolerance, here
        buffer[count++] = new float[]{vertices_IN[i][0], vertices_IN[i][1], vertices_IN[i][2]};
      }
    }
    float[][] vertices_OUT = new float[count][];
    System.arraycopy(buffer, 0, vertices_OUT, 0, count);
    return vertices_OUT;
  }

  float[][] cleanShape_joinParallelSegments (float[][] vertices_IN) {
    int n = vertices_IN.length;
    float[][] buffer = new float[n][];
    int count = 0;
    for (int i = 0; i < n; i++) {
      int prev_i = (i - 1 + n) % n;
      int next_i = (i + 1) % n;
      if (false == are3PointsIn1Line(
        vertices_IN[prev_i],
        vertices_IN[i],
        vertices_IN[next_i]
      )) {
        buffer[count++] = new float[]{vertices_IN[i][0], vertices_IN[i][1], vertices_IN[i][2]};
      }
    }
    float[][] vertices_OUT = new float[count][];
    System.arraycopy(buffer, 0, vertices_OUT, 0, count);
    return vertices_OUT;
  }

  float[][] optimizeVertices (float[][] vertices_IN) {
    float[][] vertices_TMP = this.cleanShape_removeDuplicateVertices(vertices_IN);
    float[][] vertices_OUT = this.cleanShape_joinParallelSegments(vertices_TMP);
    return vertices_OUT;
  };

  float calculatePolygonArea(float[][] polygonVertices) {
    float sx = 0, sy = 0, sz = 0;
    int n = polygonVertices.length;
    for (int i = 0; i < n; i++) {
      int next_i = (i + 1) % n;
      float[] p1 = polygonVertices[i];
      float[] p2 = polygonVertices[next_i];
      sx += p1[1] * p2[2] - p1[2] * p2[1];
      sy += p1[2] * p2[0] - p1[0] * p2[2];
      sz += p1[0] * p2[1] - p1[1] * p2[0];
    }
    return 0.5 * sqrt(sx * sx + sy * sy + sz * sz); // unit m2
  }

  boolean isPointOnSegment(float[] point, float[] pStart, float[] pEnd) {
    float L1 = this.vec3_mag(this.vec3_diff(pStart, point));
    float L2 = this.vec3_mag(this.vec3_diff(point, pEnd));
    float L3 = this.vec3_mag(this.vec3_diff(pStart, pEnd));
    return this.is_zero(L3 -(L2 + L1), this.EPSILON_POSITION);
  }

  float[] getBetween(float[] point1, float[] point2, float ratio) {
    float inv = 1.0 - ratio;
    return new float[] {
      point1[0] * ratio + point2[0] * inv,
      point1[1] * ratio + point2[1] * inv,
      point1[2] * ratio + point2[2] * inv
    };
  }

  float[] intersect_segmentXsegment (float[] A1, float[] A2, float[] B1, float[] B2) {
    if (arePointsClose(A1, B1)) return getBetween(A1, B1, 0.5);
    if (arePointsClose(A1, B2)) return getBetween(A1, B2, 0.5);
    if (arePointsClose(A2, B1)) return getBetween(A2, B1, 0.5);
    if (arePointsClose(A2, B2)) return getBetween(A2, B2, 0.5);
    if (isPointOnSegment(A1, B1, B2)) return A1;
    if (isPointOnSegment(A2, B1, B2)) return A2;
    if (isPointOnSegment(B1, A1, A2)) return B1;
    if (isPointOnSegment(B2, A1, A2)) return B2;
    float[] Axis_A = this.vec3_unit(this.vec3_diff(A1, A2));
    float[] Axis_B = this.vec3_unit(this.vec3_diff(B1, B2));
    if (true == this.is_zero(1 - Math.abs(this.vec3_dot(Axis_A, Axis_B)), this.EPSILON_DIRECTION)) {
      return new float[] {FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};
    }
    float[] cross_vect = this.vec3_cross(Axis_A, Axis_B);
    float cross_dist = this.vec3_mag(cross_vect);
    if (this.is_zero(cross_dist)) {
      return new float[] {FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};
    }
    float invCrossDistSq = 1.0 / (cross_dist * cross_dist);
    float[] diffB1A1 = this.vec3_diff(A1, B1);
    float rA = this.vec3_dot(this.vec3_cross(diffB1A1, Axis_B), cross_vect) * invCrossDistSq;
    float rB = this.vec3_dot(this.vec3_cross(diffB1A1, Axis_A), cross_vect) * invCrossDistSq;
    float[] result_A = this.vec3_sum(A1, this.vec3_scale(Axis_A, rA));
    float[] result_B = this.vec3_sum(B1, this.vec3_scale(Axis_B, rB));
    if (false == this.is_zero(this.vec3_mag(this.vec3_diff(result_A, result_B)), this.EPSILON_POSITION)) {
      return new float[] {FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};
    }
    float[] result_AxB = getBetween(result_A , result_B, 0.5);
    if (false == isPointOnSegment(result_AxB, A1, A2)) return new float[] {FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};
    if (false == isPointOnSegment(result_AxB, B1, B2)) return new float[] {FLOAT_undefined, FLOAT_undefined, FLOAT_undefined};
    return result_AxB;
  }

  // Minimum distance between two 3D line SEGMENTS (not infinite lines,
  // and not requiring them to actually touch) - the standard clamped-
  // parametric closest-point algorithm (Ericson, "Real-Time Collision
  // Detection" 5.1.9), added specifically for attemptClashDetection.pde:
  // intersect_segmentXsegment() just above only ever returns a result
  // when the two segments truly meet (exactly, within floating-point
  // tolerance) and returns "undefined" for two skew segments that pass
  // close by without touching - exactly the normal case for two
  // Polylines (a road and a track) that cross at different elevations
  // but genuinely conflict if one needs the other's corridor clear.
  // Returns {closestOnA_x, closestOnA_y, closestOnA_z, closestOnB_x,
  // closestOnB_y, closestOnB_z, distance, gapX, gapY, gapZ} - the
  // nearest point on each segment (for reporting/display - world
  // scale, so its own precision is capped by float32 storage the same
  // as any other modeled point, same ceiling no computation here
  // changes), the distance between them, and that same gap as a plain
  // vector (closestOnA - closestOnB, attemptClashDetection.pde's own
  // box-model horizontal/vertical split needs the components, not
  // just the magnitude - see that file's own CLEARANCE comment). Unlike
  // intersect_segmentXsegment(), this is always defined (never
  // FLOAT_undefined) - "how far apart are these two segments" always
  // has an answer, even for two parallel, skew, or coincident ones.
  // Correctly handles the nearest approach landing at either segment's
  // own endpoint (a shared or near-shared vertex) with no special-
  // casing needed at the call site - the clamps below are exactly what
  // make that case fall out right.
  //
  // DOUBLE PRECISION, AND DISTANCE/GAP COMPUTED IN DELTA SPACE (session
  // discussion: "should we use double for collision detection?", then
  // "how bad is our detection 150km from the origin?") - two distinct
  // fixes, both scoped to this one function's own internals, neither
  // touching its float[]-in/float[]-out signature or any other
  // function:
  //
  // 1) d1/d2/r (below) are each a difference of two points that are
  //    always within a factor of 2 of each other in magnitude for any
  //    real segment, so computing them is already exact in float32
  //    (Sterbenz's lemma) - widening THAT step to double recovers
  //    nothing. What double actually protects is the arithmetic built
  //    from these small deltas next: a/e/b/c/f/denom below multiply
  //    and difference several dot products of already-squared
  //    quantities, and denom = a*e - b*b specifically is a subtraction
  //    of two nearly-equal numbers whenever segments A and B are
  //    nearly (not exactly) parallel - float32's ~7 significant digits
  //    get eaten fast right there, and the division that follows
  //    amplifies whatever's left. Double buys real headroom on exactly
  //    that division, independent of how far the scene sits from the
  //    origin - two nearly-parallel corridors right at the origin have
  //    the same instability as two 150km out.
  //
  // 2) dist (and the new gapX/Y/Z below) are computed directly from
  //    d1/d2/r/s/t - quantities that are already small/local, however
  //    far the scene itself sits from the origin - rather than by
  //    reconstructing closestA/closestB as big absolute coordinates
  //    and then resubtracting THOSE (this function used to compute
  //    `dist = vec3_dist(closestA, closestB)`, and
  //    attemptClashDetection.pde used to resubtract bestOnA/bestOnB
  //    the same way for its own horizontal/vertical split). Each
  //    reconstructed absolute point independently rounds to its own
  //    magnitude's own float32 ULP first (around 1.5cm at 150km from
  //    the origin) - resubtracting two independently-rounded big
  //    numbers can manufacture centimeters of spurious gap on top of
  //    that, purely from how the arithmetic was ordered, not from any
  //    real ambiguity in the input data. Working the whole way through
  //    in delta space (closestA - closestB = (A1-B1) + s*d1 - t*d2 = r
  //    + s*d1 - t*d2, algebraically identical, never materializing
  //    either big absolute point for this purpose) removes that
  //    avoidable error entirely - what's left is only the one, truly
  //    irreducible ceiling: the ~1.5cm-at-150km resolution the INPUT
  //    coordinates already carry from being stored as float32 in the
  //    first place, which no downstream computation, in float or
  //    double, can recover (the data was already rounded before this
  //    function ever saw it). closestA/closestB themselves are kept
  //    exactly as before (plain float32 reconstruction) - they're
  //    for display/location reporting, where that ceiling was already
  //    being accepted anyway, and nothing here claims otherwise.
  float[] closestPoints_segmentXsegment (float[] A1, float[] A2, float[] B1, float[] B2) {
    double d1x = (double) A2[0] - A1[0]; // A2 - A1 - direction along segment A
    double d1y = (double) A2[1] - A1[1];
    double d1z = (double) A2[2] - A1[2];
    double d2x = (double) B2[0] - B1[0]; // B2 - B1 - direction along segment B
    double d2y = (double) B2[1] - B1[1];
    double d2z = (double) B2[2] - B1[2];
    double rx = (double) A1[0] - B1[0]; // A1 - B1
    double ry = (double) A1[1] - B1[1];
    double rz = (double) A1[2] - B1[2];

    double a = d1x * d1x + d1y * d1y + d1z * d1z; // squared length of segment A
    double e = d2x * d2x + d2y * d2y + d2z * d2z; // squared length of segment B
    // Squared-length tolerance - NOT this.EPSILON_POSITION itself (a
    // linear-distance tolerance tuned for how close two POINTS are,
    // used everywhere else in this file): a or e this small means
    // segment A/B is itself degenerate (its own two endpoints
    // effectively coincide), a different thing from the two segments
    // being close to each other.
    double lenEps = (double) this.EPSILON_POSITION * this.EPSILON_POSITION;

    double s, t;

    if (a <= lenEps && e <= lenEps) {
      // Both segments are degenerate points - the only possible answer.
      s = 0;
      t = 0;
    } else if (a <= lenEps) {
      // Segment A is a point - project it onto segment B only.
      s = 0;
      double dot_d2_r = d2x * rx + d2y * ry + d2z * rz;
      t = constrainD(dot_d2_r / e, 0, 1);
    } else {
      double c = d1x * rx + d1y * ry + d1z * rz;
      if (e <= lenEps) {
        // Segment B is a point - project it onto segment A only.
        t = 0;
        s = constrainD(-c / a, 0, 1);
      } else {
        double b = d1x * d2x + d1y * d2y + d1z * d2z;
        double f = d2x * rx + d2y * ry + d2z * rz;
        double denom = a * e - b * b; // 0 exactly when segments A and B run parallel
        s = (denom != 0) ? constrainD((b * f - c * e) / denom, 0, 1) : 0;
        t = (b * s + f) / e;
        // t landing outside [0,1] means the unclamped closest point on
        // B falls off its own segment - reclamp t, then recompute s
        // against that corrected t (the standard two-step clamp;
        // clamping s and t independently can otherwise converge to the
        // wrong pair of points right near a segment's own endpoint).
        if (t < 0) {
          t = 0;
          s = constrainD(-c / a, 0, 1);
        } else if (t > 1) {
          t = 1;
          s = constrainD((b - c) / a, 0, 1);
        }
      }
    }

    // Absolute, display/location-only reconstruction - plain float32,
    // same ceiling every other modeled point already carries (this
    // function's own header comment on why that's fine here but not
    // for the distance/gap below).
    float[] closestA = { A1[0] + (float) (s * d1x), A1[1] + (float) (s * d1y), A1[2] + (float) (s * d1z) };
    float[] closestB = { B1[0] + (float) (t * d2x), B1[1] + (float) (t * d2y), B1[2] + (float) (t * d2z) };

    // The gap vector (closestA - closestB), straight from the
    // already-local/small r/d1/d2/s/t above - this function's own
    // header comment on why this, not vec3_dist(closestA, closestB),
    // is what's actually origin-distance-independent.
    double gapX = rx + s * d1x - t * d2x;
    double gapY = ry + s * d1y - t * d2y;
    double gapZ = rz + s * d1z - t * d2z;
    double dist = Math.sqrt(gapX * gapX + gapY * gapY + gapZ * gapZ);

    return new float[] {
      closestA[0], closestA[1], closestA[2],
      closestB[0], closestB[1], closestB[2],
      (float) dist,
      (float) gapX, (float) gapY, (float) gapZ
    };
  }

  // Plain double constrain() - Processing's own built-in only overloads
  // float/int, not double, and this function's own double-precision
  // pass (just above) needs one.
  double constrainD (double value, double low, double high) {
    if (value < low) return low;
    if (value > high) return high;
    return value;
  }

  float computeAngleWithXYPlane(float[] A, float[] B) {
    float[] D = this.vec3_diff(A, B);
    float magnitude = this.vec3_mag(D);

    if (magnitude == 0.0f) {
        return 0.0f;
    }

    float sinTheta = Math.abs(D[2]) / magnitude;

    if (sinTheta > 1.0f) {
        sinTheta = 1.0f;
    }

    return this.asin_ang(sinTheta);
  }

  float EquationOfTime (float DateAngle) {
    return 0.01 * (9.87 * this.sin_ang(2 * DateAngle) - 7.53 * this.cos_ang(DateAngle) - 1.5 * this.sin_ang(DateAngle));
  }

  float correctHourAngle (float DateAngle, float HourAngleOrigin) {
    return EquationOfTime(DateAngle) + HourAngleOrigin;
  }

  float[] SunPositionRadiation (float DateAngle, float HourAngleOrigin, float CloudCover) {
    float HourAngle = correctHourAngle(DateAngle, HourAngleOrigin);
    float Declination = 23.45 * this.sin_ang(DateAngle - 180.0);
    float cosDeclination = this.cos_ang(Declination);
    float a = this.sin_ang(Declination);
    float hourAngle15 = 15.0 * HourAngle;
    float b = cosDeclination * -this.cos_ang(hourAngle15);
    float c = cosDeclination * this.sin_ang(hourAngle15);
    float x = c;
    float y = -(a * this.cos_ang(((float) STATION.getLatitude())) + b * this.sin_ang(((float) STATION.getLatitude())));
    float z = -a * this.sin_ang(((float) STATION.getLatitude())) + b * this.cos_ang(((float) STATION.getLatitude()));
    float Io = 1367.0; // W/m²
    Io = Io * (1.0 - (0.0334 * this.sin_ang(DateAngle)));
    float ALT_ = (this.asin_ang(z)) * PI / 180;
    float ALT_true = ALT_ + 0.061359 * (0.1594 + 1.1230 * ALT_ + 0.065656 * ALT_ * ALT_) / (1 + 28.9344 * ALT_ + 277.3971 * ALT_ * ALT_);
    float PPo = pow(FLOAT_e, (-STATION.getElevation() / 8435.2));
    float Bb = ((this.sin_ang (ALT_true * 180 / PI)) + (0.50572 * pow((57.29578 * ALT_true + 6.07995), -1.6364)));
    float m = PPo / Bb;
    float StationTurbidity;
    StationTurbidity = (2.0 - 0.2) * (0.1 * CloudCover) + 0.2;
    float AtmosphereRatio;
    if (z < 0.01) AtmosphereRatio = 0.0;
    else AtmosphereRatio = pow(FLOAT_e, (-m * StationTurbidity));
    float Idirect = Io * AtmosphereRatio; // Optical air mass: global Meteorological Database for Engineers, Planners and Education; Version 5.00 - Edition 2003
    float Idiffuse;
    if (z < 0.01) Idiffuse = 0.0;
    else Idiffuse = ((0.5 + 0.5 * (0.1 * CloudCover)) * z * (Io - Idirect)) / (1.0 - 1.4 * z * log(Idirect / Io));
    float[] return_array = {
      0, x, y, z, Idirect, Idiffuse
    };
    return return_array;
  }

  float[] SunPosition (float Latitude, float DateAngle, float HourAngleOrigin) {
    float HourAngle = correctHourAngle(DateAngle, HourAngleOrigin);
    float Declination = 23.45 * this.sin_ang(DateAngle - 180.0);
    float cosDeclination = this.cos_ang(Declination);
    float a = this.sin_ang(Declination);
    float hourAngle15 = 15.0 * HourAngle;
    float b = cosDeclination * -this.cos_ang(hourAngle15);
    float c = cosDeclination * this.sin_ang(hourAngle15);
    float x = c;
    float y = -(a * this.cos_ang(Latitude) + b * this.sin_ang(Latitude));
    float z = -a * this.sin_ang(Latitude) + b * this.cos_ang(Latitude);
    float[] return_array = {
      0, x, y, z
    };
    return return_array;
  }

  // Simplified lunar position - NOT a precise ephemeris. Unlike
  // SunPosition() above (which takes DateAngle, an integer-degree
  // position within one year - see dateAngleFromRealDate's own
  // comment), this takes EpochDay: a real, continuously-counting day
  // count (TIME.daysFromRealCivilEpoch/SHADE_EPOCH_DAY in
  // shadeViewport3D.pde) that never resets at a year boundary the way
  // DateAngle does. That matters here specifically because this
  // function's own phase/declination cycles (below) are shorter than a
  // year and have nothing to do with where DateAngle itself wraps
  // (dateAngleFromRealDate's own Mar-21 equinox-year boundary, not
  // Jan 1) - driving them off DateAngle would make the Moon's simulated
  // phase jump discontinuously there every year instead of carrying
  // over the way the real Moon's does. This model's two most visually
  // relevant departures from the Sun's own path:
  //
  // 1) It rises/sets roughly 50 minutes later each day, drifting through
  //    a full day/night cycle relative to solar time over one synodic
  //    month (~29.53 days) - near new moon it tracks the Sun closely
  //    (rising/setting together, hence invisible against the daytime
  //    sky); near full moon it's a full 12 hours out of phase (rising as
  //    the Sun sets).
  // 2) Its declination swings through a comparable range to the Sun's
  //    (same ±23.45 amplitude, for simplicity - the real extra ~5 degrees
  //    from the Moon's own orbital inclination is a second-order detail
  //    not worth the added complexity here), but on its own, faster,
  //    ~27.3-day sidereal cycle rather than the Sun's ~365.24-day one.
  //
  // correctHourAngle()'s equation-of-time correction is Sun-specific (it
  // corrects apparent solar time against clock time), so it's
  // deliberately not reused here - this function computes the Moon's own
  // hour angle directly instead.
  float[] MoonPosition (float Latitude, float EpochDay, float HourAngleOrigin) {
    // Calibration anchor for phaseAngle below: a real New Moon,
    // expressed as an EpochDay (the same Unix-epoch-anchored day count
    // TIME.daysFromRealCivilEpoch produces) plus its time-of-day as a
    // day fraction - currently 2026-12-09, 00:51 UTC (moongiant.com's
    // lunar-phase calendar for December 2026, corroborated to the
    // minute by almanac.com's own New Moon time for the same date).
    // Without an anchor like this, phaseAngle was computed straight
    // from the raw EpochDay count with no tie to any actual new moon,
    // so the simulated lunar phase - and therefore the Moon's
    // simulated hour angle/position, which is driven entirely by
    // phaseAngle below - could be off from reality by an arbitrary,
    // roughly constant offset (one originally-checked moment, in 2000,
    // was off by about 288 degrees of phase, a ~45 degree altitude /
    // ~65 degree azimuth real-world positional error).
    //
    // Re-anchored here (and originally anchored, in the same way, to
    // 2000-01-06 18:13:42 UTC / Brown Lunation Number 953) rather than
    // left on that first anchor indefinitely: this is a fixed-rate
    // (SYNODIC_MONTH_DAYS) approximation of a cycle that is not
    // actually uniform - real synodic months vary roughly 29.18-29.93
    // days, cycle to cycle, from orbital eccentricity - so error
    // accumulates the further EpochDay gets from whichever date is
    // anchored here. This session's own EXPORT.EPHEMERIS.UTC
    // verification found an ~11.7 degree (~1-day-equivalent) phase lag
    // using the 2000 anchor, checked against real-world illumination
    // data for 2026-12-03 from multiple independent sources
    // (calendardate.com, calendar-12.com, theskylive.com,
    // almanac.com) - consistent with ~26 years and 320+ cycles of
    // exactly this kind of drift. Re-anchoring near the dates this app
    // is actually used against resets that drift close to zero for the
    // foreseeable future, at the cost of it starting to accumulate
    // again, the same way, as further years pass - worth revisiting
    // again in turn, rather than a permanent fix (which would need
    // actual lunar perturbation terms, not just a different constant).
    //
    // This does not anchor declinationDateAngle's ~27.3-day cycle
    // below, which has the same unanchored-epoch structure and so can
    // carry a comparable (if smaller) offset; a similarly solid,
    // commonly-cited reference date for that cycle is harder to
    // source, and - per this function's own comment above - its
    // amplitude was already a deliberate simplification.
    // REFERENCE_NEW_MOON_EPOCH_DAY/SYNODIC_MONTH_DAYS are shared globals
    // (globalVariables.pde) rather than local constants here -
    // Calendars.generateSpringTideExceptionDays() (calendars.pde,
    // GenerateSpringTideExceptionDays command) needs this exact same
    // syzygy calibration to locate spring tide dates.
    float phaseAngle = (((360.0 * (EpochDay - REFERENCE_NEW_MOON_EPOCH_DAY) / SYNODIC_MONTH_DAYS) % 360.0) + 360.0) % 360.0;
    float declinationDateAngle = (360.0 * EpochDay / 27.3) % 360.0;

    float HourAngle = HourAngleOrigin - (phaseAngle / 360.0) * 24.0;
    float Declination = 23.45 * this.sin_ang(declinationDateAngle - 180.0);
    float cosDeclination = this.cos_ang(Declination);
    float a = this.sin_ang(Declination);
    float hourAngle15 = 15.0 * HourAngle;
    float b = cosDeclination * -this.cos_ang(hourAngle15);
    float c = cosDeclination * this.sin_ang(hourAngle15);
    float x = c;
    float y = -(a * this.cos_ang(Latitude) + b * this.sin_ang(Latitude));
    float z = -a * this.sin_ang(Latitude) + b * this.cos_ang(Latitude);

    // Position angle of the Moon's own rotation axis, relative to true
    // (celestial-pole) north - see Moon3D.computeFrame()'s own comment on
    // where this gets used (rolling the already-correct, already-tested
    // texture-lock right/up pair, rather than rebuilding any new 3D pole
    // vector from scratch - that path is exactly what caused the earlier
    // north/south bug, see buildRightUp()'s own comment).
    //
    // Derivation, kept in the same spirit/rigor as this function's own
    // Declination line just above (an engineering-style sin(eps)*sin(lambda)
    // substitute for the exact spherical sin(delta)=sin(eps)sin(lambda)):
    // the Moon's real spin axis sits almost exactly at the ecliptic pole
    // (tilted only ~1.5 degrees from it - negligible next to this model's
    // other simplifications), so treating it as fixed AT the ecliptic pole
    // and declinationDateAngle-180 as the Moon's own ecliptic longitude
    // lambda (same convention the Declination line above already uses),
    // the EXACT spherical formula for position angle P of a body sitting
    // at ecliptic longitude lambda (obliquity eps, pole at RA 270 deg/Dec
    // 90-eps) collapses - after substituting the standard ecliptic-to-
    // equatorial relations and simplifying via cos^2(delta)+sin^2(eps)
    // sin^2(lambda) = 1 - algebraically exactly to:
    //   tan(P) = -tan(eps) * cos(lambda)
    // which independently reproduces the real Moon's known behavior
    // (NASA Goddard's "Moon Phase and Libration" notes: P swings between
    // +/-eps, maximal when the Moon is near the equinoctial points of its
    // orbit, zero near the solstitial points - exactly this formula's
    // zeros/extrema at lambda = 90/270 and 0/180). The line below uses the
    // same first-order eps*cos(lambda) substitute (vs. the exact
    // -atan(tan(eps)*cos(lambda))) that Declination above already makes
    // for its own sin() counterpart - under half a degree of extra error
    // at mid-angles, negligible here.
    float positionAngleOfAxis = -23.45 * this.cos_ang(declinationDateAngle - 180.0);

    float[] return_array = {
      0, x, y, z, positionAngleOfAxis
    };
    return return_array;
  }

  float sunriseHourAngle_Raw (float Latitude, float DateAngle) {
    float Declination = 23.5 * this.sin_ang(DateAngle - 180.0);
    float q = -(this.tan_ang(Declination) * this.tan_ang(Latitude));
    if (q > 1.0) {
      return 0.0;
    } else if (q < -1.0) {
      return 24.0;
    }
    return this.acos_ang(q) / 15.0;
  }

  float Sunrise (float Latitude, float DateAngle) {
    return this.sunriseHourAngle_Raw(Latitude, DateAngle) - EquationOfTime(DateAngle);
  }

  float Sunset (float Latitude, float DateAngle) {
    return 24.0 - this.sunriseHourAngle_Raw(Latitude, DateAngle) - EquationOfTime(DateAngle);
  }

  float DayTime (float Latitude, float DateAngle) {
    float raw = this.sunriseHourAngle_Raw(Latitude, DateAngle);
    float eot = EquationOfTime(DateAngle);
    float sunrise = raw - eot;
    float sunset = 24.0 - raw - eot;
    return abs(sunset - sunrise);
  }
}

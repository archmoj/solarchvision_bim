class Moon3D {

  final static String CLASS_STAMP = "moon3D";

  final static float LONGITUDE_SPAN = 360.0;
  final static float LATITUDE_SPAN  = 180.0;
  final static float MOON_RADIUS = 1737000.0;
  final static float EARTH_MOON_DISTANCE = 384400000.0;

  // +1 or -1: absorbs the one sign ambiguity in applying
  // funcs.MoonPosition()'s positionAngleOfAxis as a roll of the
  // already-correct, already-tested texture-lock Rright/Rup pair (see
  // computeFrame()'s own comment on the roll itself). Position angle is
  // conventionally measured from true north through EAST, but this file's
  // own Rright is built as (pole x F) with F defined as "direction from
  // the sphere toward the station" (buildRightUp's own comment) - i.e.
  // the OPPOSITE sense from the usual observer-to-body line of sight the
  // East convention assumes - so Rright points WEST here, not EAST, which
  // flips this sign relative to a naive reading of the formula. Nothing
  // in this codebase's existing automated tests pins that down (the one
  // pole-direction regression test, below, only ever checked north/south,
  // never east/west handedness) - -1 was this file's own best derived
  // guess, and has since been confirmed correct by hand against a real
  // dated reference (the roll direction on screen matches reality at the
  // checked date). Flip to +1 here only if a later real comparison
  // (e.g. against NASA's "Dial-a-Moon" for a specific date/time, or JPL
  // Horizons' NP.ang for the Moon) ever shows it backwards again.
  final static float MOON_AXIS_ROLL_SIGN = -1;

  // Real moon phases: a point on the Moon is lit only when it faces the
  // Sun, regardless of which side currently faces the station - these two
  // constants shape that darkening, not the astronomy itself (see
  // computeFrame()'s own comment on where the Sun direction comes from).
  final static float DARK_SIDE_AMBIENT = 0.12; // faint earthshine-like floor
                                                // for the unlit side - not
                                                // true black.
  final static float TERMINATOR_SOFTNESS = 0.15; // half-width, in dot-
                                                   // product units, of the
                                                   // lit/dark transition
                                                   // band - a hard cutoff
                                                   // at 0 would alias
                                                   // visibly at this
                                                   // sphere's tessellation
                                                   // (lat_step/lon_step).

  float lat_step = 5; //in degrees
  float lon_step  = 5; //in degrees

  boolean displaySurface = true;
  boolean displayTexture = true;
  boolean displayShadow = true; // real moon phases (see buildSubFace's own
                                 // comment) - off shows the Moon fully lit,
                                 // same as before that was added.
  boolean displayNightSide = true; // off hides faces in total darkness
                                    // outright (see draw()'s own comment),
                                    // rather than just dimming them to
                                    // DARK_SIDE_AMBIENT. Defaults on now:
                                    // useSkyColorForNightSide (see its own
                                    // comment) needs the night side's own
                                    // geometry actually drawn - not just
                                    // skipped - to correctly occlude
                                    // whatever's behind it, like the Sun
                                    // during an eclipse.
  boolean illuminateDaySide = true; // see buildSubFace's own comment on
                                     // what this actually brightens, and
                                     // why only a narrow band near the
                                     // terminator is ever affected.

  boolean fitInSkyDome = true;

  // The naked eye sees the real Moon as close to white, both day and
  // night, but the bundled texture's own raw pixels are a fairly dark
  // gray (its actual albedo is low, closer to worn asphalt than to snow -
  // it only reads as bright against the night sky, a contrast effect a
  // flat texture can't reproduce on its own). illuminateDaySide (see its
  // own comment) addresses a different problem - the per-vertex falloff
  // near the terminator - and can't fix this: multiplying the SOURCE
  // IMAGE's own pixels once, right after loading (see load_images()), is
  // the only one of the two that actually touches the image's overall
  // exposure. 1 leaves it unchanged; 1.25 raises it by a quarter (clamped
  // at 255).
  float brightenLevel = 1.25;

  // By daylight the real Moon never actually reads as gray - what little
  // of it isn't lost in the sky's own glare looks tinted toward the sky's
  // own blue, same as any other distant pale object seen through daytime
  // atmosphere (the same scattering that makes the sky itself blue).
  // skyColor is that daytime sky color; mixWithSkyColor (see
  // brightenTexture() and writeFaceWIN3D() for where it's actually used)
  // toggles blending HALF of it additively into both the stored texture
  // and the per-vertex brightness - additively, not as a multiplicative
  // tint, because a plain tint (texture_color * gray/255) drives any
  // color toward black as gray drops, losing the blue entirely right
  // where it matters most: the Moon's own shadowed regions, which during
  // the day are still lit by the sky's own scattered light, not true
  // night-black.
  boolean mixWithSkyColor = true;

  // Paints faces in total darkness with Sky3D's own flat sky color
  // instead of the usual (optionally sky-tinted) dark gray - see
  // writeFaceWIN3D()'s own comment for exactly which faces this reaches.
  // Visually, this makes the night side blend seamlessly into the sky
  // except where it's actually in front of something else - which is
  // the point: with displayNightSide also on (its own default now, for
  // exactly this reason) the night side's geometry is still genuinely
  // there and still occludes correctly, so a solar eclipse - the Moon
  // passing in front of the Sun - shows the Sun's disk correctly
  // "bitten into" by the Moon's silhouette, rather than either an
  // ugly dark disk sitting in front of the Sun (useSkyColorForNightSide
  // off) or the Sun wrongly showing through where the Moon should be
  // blocking it (displayNightSide off).
  boolean useSkyColorForNightSide = true;

  String Filename;

  PImage Map;

  class FaceVertex {
    float x, y, z;
    float u, v;
    float brightness; // 0..1 - see DARK_SIDE_AMBIENT/TERMINATOR_SOFTNESS
    float facing; // dot(this point's own outward normal, frame.F) - >0
                  // faces the station, <=0 faces away; see draw()'s own
                  // comment on why this always matters now, not just when
                  // displayNightSide hides anything.
  }

  void load_images () {
    this.Map = loadImage(this.Filename);
    // brightenTexture()'s own bake is deferred to ensureTextureBrightened()
    // (below), not run here - see its own comment on why. this.Map is
    // freshly loaded, unbaked pixels - capture that pristine state and
    // reset the guard, so a reload (e.g. a test calling load_images() a
    // second time, or a project that reloads its own Moon texture) bakes
    // from scratch instead of either skipping the bake entirely or
    // compounding it onto whatever the previous image happened to end on.
    this.Map.loadPixels();
    this.originalPixels = this.Map.pixels.clone();
    this.textureBrightenedForSkyIsBlack = null;
  }

  int[] originalPixels; // this.Map's own pixels exactly as loaded, before
                         // any bake - ensureTextureBrightened() (below)
                         // restores this.Map's pixels from this pristine
                         // copy immediately before every call to
                         // brightenTexture(), which itself still reads/
                         // writes img.pixels directly and is otherwise
                         // unchanged (and still independently unit-tested
                         // that way - see Moon3DTest.java's own brighten-
                         // Texture() tests), so re-baking (needed whenever
                         // Sky3D.skyIsBlack() changes) can never compound
                         // brightenLevel or a stale sky tint on top of a
                         // previous bake's own output.

  Boolean textureBrightenedForSkyIsBlack = null; // null = never baked yet;
                                                  // otherwise the Sky3D.
                                                  // skyIsBlack() value
                                                  // this.Map's current
                                                  // pixels were last baked
                                                  // for - see
                                                  // ensureTextureBrightened().

  // brightenTexture()'s own "right after loading" bake (its own comment)
  // used to run straight out of load_images() - called from setup(),
  // before ANY command/script line (including a project's own saved
  // Hour/Day/Year, or a command/test/*.svs script's "Hour 13") has had a
  // chance to run. Its mixWithSkyColor branch reads halfSkyColor() ->
  // Sky3D.currentFlatColor() -> Sky3D.skyIsBlack(), which is itself a
  // live function of STATION/SHADE_DATE_ANGLE/SHADE_HOUR_ANGLE AND (since
  // "moon space black sky") the camera's own current position - at
  // setup() time (or at the very first frame, before the camera's real
  // position has settled) those could easily be wrong for what the scene
  // actually ends up being shown at, so a bake taken right then could
  // permanently lock in the wrong sky-color contribution.
  // This went unnoticed for SHADE_HOUR_ANGLE as long as its own bare-
  // construction default was a fixed, always-daytime 10 - close enough to
  // most scenes' own real hour that a stale bake was never visibly wrong
  // (see e.g. command/test/solids.svs's own baseline - "the moon's cache
  // bug during initialization"). The SAME class of bug resurfaced for the
  // camera: this bake used to be a true ONE-TIME thing (a plain boolean
  // guard), so if it happened to fire while Sky3D.skyIsBlack() read true
  // only transiently (e.g. the camera's starting position before a
  // project's own saved view settles in), the texture's own sky-tint
  // contribution got stuck at "black" for the rest of the session even
  // once the camera and sky were correctly back in daylight - the
  // already-live per-vertex tint (tintColorForGray()/vertexColor(), which
  // IS recomputed on every win3DCache rebuild) kept tracking the real sky
  // fine, so the Moon read as merely dimmer/grayer than it should, not
  // outright night-black.
  // Fixed the same way as before for the timing (still only baked inside
  // build_win3DCache(), so SHADE_HOUR_ANGLE/SHADE_DATE_ANGLE/camera are
  // always this frame's real, settled values - see draw()'s own frame-
  // ordering) AND by making the guard track Sky3D.skyIsBlack() itself,
  // not just "has this run once ever" - so a later flip (sky going from
  // black to lit or back) re-bakes to match, exactly the same cadence
  // win3DCache_isValid() already uses (it already keys off
  // Sky3D.skyIsBlack() too - see win3DCache_isValid()'s own comment),
  // rather than only ever matching whichever value happened to be true
  // the very first time this ran.
  void ensureTextureBrightened () {
    boolean skyIsBlack = Sky3D.skyIsBlack();
    if (this.textureBrightenedForSkyIsBlack != null && this.textureBrightenedForSkyIsBlack == skyIsBlack) return;
    this.textureBrightenedForSkyIsBlack = skyIsBlack;
    // Restore this.Map's own pixels to their pristine, just-loaded state
    // (originalPixels' own comment) before baking - brightenTexture()
    // below reads straight out of img.pixels and writes back into it, so
    // without this a re-bake (needed whenever Sky3D.skyIsBlack() changes)
    // would multiply brightenLevel and add another sky tint on top of
    // the PREVIOUS bake's own output, instead of starting fresh from the
    // real texture every time, same as the very first bake does.
    this.Map.loadPixels();
    System.arraycopy(this.originalPixels, 0, this.Map.pixels, 0, this.originalPixels.length);
    this.Map.updatePixels();
    brightenTexture(this.Map, this.brightenLevel);
  }

  // Half of skyColor's own R/G/B, as {r, g, b} - shared by brightenTexture()
  // and writeFaceWIN3D(), the two places that actually mix it in, so the
  // split between them never drifts out of sync with each other or with
  // skyColor itself. Sky3D.currentFlatColor() - not the always-blue
  // Sky3D.flatColor directly - so a night-sky Moon tints towards black
  // like the dome itself does, rather than always towards daytime blue
  // regardless of whether the Sun is actually up.
  int[] halfSkyColor () {
    color skyColor = Sky3D.currentFlatColor();
    return new int[]{
      ((skyColor >> 16) & 0xFF) / 2,
      ((skyColor >> 8) & 0xFF) / 2,
      (skyColor & 0xFF) / 2
    };
  }

  // The tint()/fill() RGB for a given 0-255 gray brightness value - sky
  // is halfSkyColor() when mixWithSkyColor is on, or null when it's off
  // (a plain gray, same as before mixWithSkyColor existed). Pulled out of
  // writeFaceWIN3D() itself so this part of it - unlike the
  // WIN3D.graphics calls around it - is directly testable.
  int[] tintColorForGray (int gray, int[] sky) {
    if (sky == null) return new int[]{gray, gray, gray};
    return new int[]{
      min(255, gray + sky[0]),
      min(255, gray + sky[1]),
      min(255, gray + sky[2])
    };
  }

  // The tint()/fill() RGB for one vertex, given its own brightness -
  // useSkyColorForNightSide (see its own comment) overrides
  // tintColorForGray() entirely with Sky3D's own current flat sky color
  // (Sky3D.currentFlatColor() - black at night, same as halfSkyColor()
  // above, rather than the always-blue Sky3D.flatColor directly), but
  // only for vertices truly AT the dark floor, not just dim: solar
  // eclipses only happen at new moon, where the whole visible disk
  // already sits at that floor (this app's one-sided culling, see
  // shouldDrawSubFace(), already keeps the lit far side out of view), so
  // there's no real need to blend smoothly through the thin terminator
  // band the way brightness itself does - a vertex is either part of the
  // eclipsing silhouette or it isn't.
  int[] vertexColor (float brightness, int[] sky) {
    if (this.useSkyColorForNightSide && brightness <= DARK_SIDE_AMBIENT + 0.001) {
      color skyColor = Sky3D.currentFlatColor();
      return new int[]{
        (skyColor >> 16) & 0xFF,
        (skyColor >> 8) & 0xFF,
        skyColor & 0xFF
      };
    }
    return tintColorForGray(round(255 * brightness), sky);
  }

  // Multiplies every pixel's own R/G/B by level, then (when
  // mixWithSkyColor) adds half of skyColor on top of that - in place,
  // clamped to 255 - once, right after loading (see load_images()), not
  // per-vertex/per-frame like illuminateDaySide's own tint() (see
  // writeFaceWIN3D), which modulates how a SINGLE loaded frame gets
  // drawn, not the texture's own stored pixels. A plain RGB multiply (for
  // the level part), rather than converting to HSB and scaling brightness
  // alone, is enough here since the bundled Moon texture is already close
  // to grayscale (R=G=B), so there's essentially no hue of its own to
  // preserve or risk shifting.
  void brightenTexture (PImage img, float level) {
    if (level == 1 && !this.mixWithSkyColor) return; // no-op - skip the loadPixels()/updatePixels() cost for nothing
    int[] sky = this.mixWithSkyColor ? halfSkyColor() : new int[]{0, 0, 0};
    img.loadPixels();
    for (int i = 0; i < img.pixels.length; i++) {
      int c = img.pixels[i];
      int a = (c >> 24) & 0xFF;
      int r = min(255, sky[0] + round(((c >> 16) & 0xFF) * level));
      int g = min(255, sky[1] + round(((c >> 8) & 0xFF) * level));
      int b = min(255, sky[2] + round((c & 0xFF) * level));
      img.pixels[i] = (a << 24) | (r << 16) | (g << 8) | b;
    }
    img.updatePixels();
  }

  // An orthonormal (right, up) pair perpendicular to the given forward
  // vector, using the celestial pole as a stable "roughly up" reference -
  // shared by the Earth-facing texture lock (forward = F) and the
  // Sun-facing grid reorientation (forward = S) below, since both need
  // the exact same construction, just with a different forward vector.
  // Returns {rightX, rightY, rightZ, upX, upY, upZ}.
  float[] buildRightUp (float forwardX, float forwardY, float forwardZ, float stationLat) {
    // This is the NORTH celestial pole, not the south one - confirmed by
    // hand against the real compiled app: dot this against funcs.
    // SunPosition()'s own output at a genuinely high (northern) vs. low
    // (southern) declination and the north one comes out positive here,
    // the south one negative. (Earlier derivations in this file assumed
    // the negated version - substituting Declination=90 into
    // SunPosition()'s formula - was already north, which is what put the
    // real Moon's north pole visibly at the bottom of its own texture:
    // the "up" built from the south pole ends up pointing south.)
    float poleX = 0;
    float poleY = funcs.cos_ang(stationLat);
    float poleZ = funcs.sin_ang(stationLat);

    // right = pole x forward
    float rightX = poleY * forwardZ - poleZ * forwardY;
    float rightY = poleZ * forwardX - poleX * forwardZ;
    float rightZ = poleX * forwardY - poleY * forwardX;
    float rightLen = sqrt(rightX * rightX + rightY * rightY + rightZ * rightZ);
    if (rightLen < 0.0001) {
      // Degenerate only if forward sits exactly on the celestial pole
      // itself (not physically possible for F or S here - Declination
      // maxes out at 23.45 - but guarded for safety rather than risking
      // a NaN).
      rightX = 1;
      rightY = 0;
      rightZ = 0;
      rightLen = 1;
    }
    rightX /= rightLen;
    rightY /= rightLen;
    rightZ /= rightLen;

    // up = forward x right
    float upX = forwardY * rightZ - forwardZ * rightY;
    float upY = forwardZ * rightX - forwardX * rightZ;
    float upZ = forwardX * rightY - forwardY * rightX;

    return new float[]{rightX, rightY, rightZ, upX, upY, upZ};
  }

  // Everything buildSubFace used to recompute from scratch on every one of
  // its calls (1296 per draw() at the default lat_step=5/lon_step=10 - 36
  // x 36 - and some of it 4x again per call, once per vertex) that doesn't
  // actually depend on that call's own (Alpha, Beta): the station tilt,
  // tA/tB from MoonPosition(), and the tidal-locking (forward, up, right)
  // frame. None of it changes within one draw() call, so it's computed
  // once there instead and passed in - same refactor as sun3D.pde.
  class SkyFrame {
    float ta;
    float tA, tB;
    // F ("forward"): direction from the sphere toward the station. Used
    // for the translation step below (equivalent to -d*F, see its own
    // comment) regardless of displayTexture, and additionally as the
    // tidal-locking frame's forward axis when displayTexture is on.
    float Fx, Fy, Fz;
    // Rup/Rright: only meaningful (and only computed) when displayTexture
    // is on - see buildSubFace's own comment on why locking F alone isn't
    // enough.
    float Rupx, Rupy, Rupz;
    float Rrightx, Rrighty, Rrightz;
    // The Moon's own position angle of axis (degrees, relative to true
    // celestial north) - see funcs.MoonPosition()'s own comment for the
    // derivation, and the displayTexture block below for how it's
    // actually applied (a roll of Rright/Rup around F, not a rebuilt pole
    // vector). Always populated (not gated on displayTexture) so it stays
    // directly testable regardless of that toggle.
    float positionAngleOfAxis;
    // Direction from the station toward the Sun, in this SAME frame -
    // used for phase shading (see buildSubFace's own comment). The real
    // Moon is lit by the Sun regardless of which side currently faces
    // Earth, which is exactly what makes it show phases in the first
    // place - station-to-Sun stands in for Moon-to-Sun here, the same
    // simplification already implicit in reusing the Sun's own real
    // position (see funcs.SunPosition) rather than computing a separate,
    // Moon-centered one: the Earth-Moon distance is negligible next to
    // the Earth-Sun one, so the Sun's direction barely changes between
    // the two vantage points.
    float Sx, Sy, Sz;
    // (Gright, Gup, S) is the grid's own basis - the mesh (buildSubFace's
    // own Alpha/Beta loop) is built directly in this basis instead of the
    // old body-frame/celestial-pole one, so the grid's own "latitude"
    // lines become circles of constant angle from the Sun - exactly what
    // the terminator (brightness's own lit/dark boundary) already is.
    // That's what keeps displayNightSide's cutoff following an actual
    // grid line/mesh boundary instead of slicing diagonally across faces
    // at this sphere's tessellation (see buildSubFace's own comment) -
    // only computed, and only used, when displayShadow is on; the
    // texture's own lock to F/Rup/Rright below is entirely unaffected by
    // this - the grid defines where the mesh's faces/edges fall, the
    // texture lock defines what's painted on them, independently.
    float Grightx, Grighty, Grightz;
    float Gupx, Gupy, Gupz;
  }

  SkyFrame computeFrame () {
    SkyFrame f = new SkyFrame();

    float stationLat = ((float) STATION.getLatitude());
    f.ta = 90 - stationLat;

    // Real position tracking, same architecture as sun3D.pde: MoonR/tA/tB
    // move the sphere's POSITION across the sky via the translation
    // step in buildSubFace, using SHADE_EPOCH_DAY/SHADE_HOUR_ANGLE -
    // not SHADE_DATE_ANGLE, the Sun's own input (see funcs.MoonPosition's
    // own comment for why, and for what this simplified model does and
    // doesn't capture).
    float[] MoonR = funcs.MoonPosition(stationLat, SHADE_EPOCH_DAY, SHADE_HOUR_ANGLE);
    f.tA = funcs.asin_ang(MoonR[3]);
    f.tB = funcs.atan2_ang(MoonR[2], MoonR[1]);
    f.positionAngleOfAxis = MoonR[4];

    f.Fx = -funcs.cos_ang(f.tB) * funcs.cos_ang(f.tA);
    f.Fy = -funcs.sin_ang(f.tB) * funcs.cos_ang(f.tA);
    f.Fz = -funcs.sin_ang(f.tA);

    // Sun direction for phase shading - needed regardless of
    // displayTexture (an untextured Moon should still show phases via
    // plain fill() shading - see writeFaceWIN3D), but not at all when
    // displayShadow is off (buildSubFace skips using it then - see its
    // own comment), same as Rup/Rright below being skipped when
    // !displayTexture. SunPosition() returns a unit vector already in
    // this exact frame (confirmed by hand: this is the same relationship
    // sun3D.pde's own Fx/Fy/Fz have to its own tA/tB, just not negated
    // here since Fx/Fy/Fz above are themselves the negation of
    // SunPosition's raw output).
    if (this.displayShadow) {
      float[] SunR = funcs.SunPosition(stationLat, SHADE_DATE_ANGLE, SHADE_HOUR_ANGLE);
      f.Sx = SunR[1];
      f.Sy = SunR[2];
      f.Sz = SunR[3];

      // Grid basis (see SkyFrame's own comment on Gright/Gup) - same
      // construction as F/Rup/Rright below, just built from S instead.
      float[] gridRightUp = buildRightUp(f.Sx, f.Sy, f.Sz, stationLat);
      f.Grightx = gridRightUp[0];
      f.Grighty = gridRightUp[1];
      f.Grightz = gridRightUp[2];
      f.Gupx = gridRightUp[3];
      f.Gupy = gridRightUp[4];
      f.Gupz = gridRightUp[5];
    }

    // Tidal locking, same (forward, up, right) construction as sun3D.pde -
    // a plain (lat, lon) shift only locks WHICH POINT faces the station,
    // not the texture's roll around that point (checked by hand, same
    // conclusion as sun3D.pde: it isn't enough on its own). F is "which
    // point faces the station"; the pole reference used here is the
    // NORTH celestial pole (see buildRightUp()'s own comment on how
    // that's confirmed, and the real bug it caused when it was backwards).
    if (this.displayTexture) {
      float[] textureRightUp = buildRightUp(f.Fx, f.Fy, f.Fz, stationLat);
      float rightX = textureRightUp[0];
      float rightY = textureRightUp[1];
      float rightZ = textureRightUp[2];
      float upX = textureRightUp[3];
      float upY = textureRightUp[4];
      float upZ = textureRightUp[5];

      // Roll (right, up) around F by the Moon's own position angle of
      // axis (see f.positionAngleOfAxis/funcs.MoonPosition()'s own
      // comment for the derivation, and MOON_AXIS_ROLL_SIGN's own comment
      // for the one open sign question). A plain 2D rotation in the
      // (right, up) plane - both are already unit length and
      // perpendicular to each other and to F, so this keeps them that
      // way, it just spins which way "up" (and so the texture's own
      // north pole) points around F, without touching F/WHICH point
      // faces the station at all.
      float roll = MOON_AXIS_ROLL_SIGN * f.positionAngleOfAxis;
      float cosRoll = funcs.cos_ang(roll);
      float sinRoll = funcs.sin_ang(roll);
      f.Rrightx = rightX * cosRoll - upX * sinRoll;
      f.Rrighty = rightY * cosRoll - upY * sinRoll;
      f.Rrightz = rightZ * cosRoll - upZ * sinRoll;
      f.Rupx = rightX * sinRoll + upX * cosRoll;
      f.Rupy = rightY * sinRoll + upY * cosRoll;
      f.Rupz = rightZ * sinRoll + upZ * cosRoll;
    }

    return f;
  }

  // --- WIN3D retained-mode cache --------------------------------------------
  // Same shape as sun3D.pde's own sun-disc cache: draw() is WIN3D-only
  // already, so a straight build-once-and-replay. Position depends on
  // station-latitude, SHADE_HOUR_ANGLE, and SHADE_EPOCH_DAY (the Moon's
  // own real-position input, see funcs.MoonPosition's own comment on why
  // it's not SHADE_DATE_ANGLE); phase shading additionally depends on
  // the Sun's own direction (via computeFrame()'s own SunPosition()
  // call, which does use SHADE_DATE_ANGLE) plus the handful of toggles
  // below. Both SHADE_DATE_ANGLE and SHADE_EPOCH_DAY need checking here
  // even though sync_SHADE_DATE_ANGLE() always sets them together:
  // dateAngleFromRealDate repeats its own last value once per
  // solarchvisionMonthLength position (see its own comment) while
  // SHADE_EPOCH_DAY keeps advancing underneath it, so SHADE_DATE_ANGLE
  // alone would miss a real phase change on exactly those days.
  // win3DCache_skyIsBlack is the one key below that DOES touch the
  // camera (Sky3D.skyIsBlack() -> cameraIsOutsideAtmosphere() -> the
  // live WIN3D.cameraPositionScaled() - sky3D.pde's own comment) - the
  // brightness formula above (buildSubFace()) reads it, so a pure
  // dolly/zoom move across the atmosphere's own boundary has to
  // invalidate this cache too, not just an Hour/Day/Year change.
  PShape win3DCache = null;
  float win3DCache_stationLat = Float.NaN;
  int win3DCache_SHADE_DATE_ANGLE = Integer.MIN_VALUE;
  int win3DCache_SHADE_HOUR_ANGLE = Integer.MIN_VALUE;
  long win3DCache_SHADE_EPOCH_DAY = Long.MIN_VALUE;
  boolean win3DCache_displayTexture = true;
  boolean win3DCache_displayShadow = true;
  boolean win3DCache_displayNightSide = true;
  boolean win3DCache_illuminateDaySide = true;
  boolean win3DCache_mixWithSkyColor = true;
  boolean win3DCache_useSkyColorForNightSide = true;
  boolean win3DCache_fitInSkyDome = true;
  float win3DCache_celestialMagnification = Float.NaN;
  float win3DCache_skyRadius = Float.NaN;
  boolean win3DCache_skyIsBlack = false;

  boolean win3DCache_isValid () {
    return this.win3DCache != null &&
      this.win3DCache_stationLat                == ((float) STATION.getLatitude()) &&
      this.win3DCache_SHADE_DATE_ANGLE           == SHADE_DATE_ANGLE &&
      this.win3DCache_SHADE_HOUR_ANGLE           == SHADE_HOUR_ANGLE &&
      this.win3DCache_SHADE_EPOCH_DAY            == SHADE_EPOCH_DAY &&
      this.win3DCache_displayTexture             == this.displayTexture &&
      this.win3DCache_displayShadow              == this.displayShadow &&
      this.win3DCache_displayNightSide           == this.displayNightSide &&
      this.win3DCache_illuminateDaySide          == this.illuminateDaySide &&
      this.win3DCache_mixWithSkyColor            == this.mixWithSkyColor &&
      this.win3DCache_useSkyColorForNightSide    == this.useSkyColorForNightSide &&
      this.win3DCache_fitInSkyDome               == this.fitInSkyDome &&
      this.win3DCache_celestialMagnification     == celestialMagnification &&
      this.win3DCache_skyRadius                  == Sky3D.radius &&
      this.win3DCache_skyIsBlack                 == Sky3D.skyIsBlack();
  }

  void win3DCache_recordState () {
    this.win3DCache_stationLat                = ((float) STATION.getLatitude());
    this.win3DCache_SHADE_DATE_ANGLE           = SHADE_DATE_ANGLE;
    this.win3DCache_SHADE_HOUR_ANGLE           = SHADE_HOUR_ANGLE;
    this.win3DCache_SHADE_EPOCH_DAY            = SHADE_EPOCH_DAY;
    this.win3DCache_displayTexture             = this.displayTexture;
    this.win3DCache_displayShadow              = this.displayShadow;
    this.win3DCache_displayNightSide           = this.displayNightSide;
    this.win3DCache_illuminateDaySide          = this.illuminateDaySide;
    this.win3DCache_mixWithSkyColor            = this.mixWithSkyColor;
    this.win3DCache_useSkyColorForNightSide    = this.useSkyColorForNightSide;
    this.win3DCache_fitInSkyDome               = this.fitInSkyDome;
    this.win3DCache_celestialMagnification     = celestialMagnification;
    this.win3DCache_skyRadius                  = Sky3D.radius;
    this.win3DCache_skyIsBlack                 = Sky3D.skyIsBlack();
  }

  PShape build_win3DCache () {
    // Runs brightenTexture()'s sky-tint bake the first time it's actually
    // safe to, and re-runs it whenever Sky3D.skyIsBlack() has since
    // changed (see ensureTextureBrightened()'s own comment) - this cache
    // only rebuilds on-demand (win3DCache_isValid(), above) and already
    // keys off Sky3D.skyIsBlack() itself, so this never re-bakes any more
    // often than the rest of the cache already rebuilds anyway.
    this.ensureTextureBrightened();

    // ONE shape, QUADS mode, for the whole sphere - see model1Ds.pde's own
    // fix for why: plain beginShape() is generic POLYGON mode, GLU-
    // tessellated and retained per shape. buildSubFace() always returns
    // exactly 4 vertices and shouldDrawSubFace() below skips a whole cell
    // or none of it (never a partial quad), so QUADS mode is always valid.
    PShape shape = createShape();
    shape.beginShape(QUADS);
    shape.noStroke();
    if (this.displayTexture) {
      shape.texture(this.Map); // bound once for the whole sphere, not per quad
    }

    float ScaleX  = 1;
    float ScaleY  = 1;
    float CEN_lon = 0;
    float CEN_lat = 0;

    float r = MOON_RADIUS * celestialMagnification;
    float d = EARTH_MOON_DISTANCE - FLOAT_r_Earth;

    if(this.fitInSkyDome) {

      // fit the moon inside the sky sphere
      // bring it closer and resize it
      r *= Sky3D.radius / d;

      d = Sky3D.radius;

      // place it slightly closer to avoid collision with the sun geometry
      d *= 0.975;
      r *= 0.975;
    }

    SkyFrame frame = computeFrame();

    for (float Alpha = 90; Alpha > -90; Alpha -= this.lat_step) {
      if (this.displayShadow && !this.displayNightSide && rowIsEntirelyDark(Alpha)) continue;

      for (float Beta = 180; Beta > -180; Beta -= this.lon_step) {
        FaceVertex[] subFace = buildSubFace(Alpha, Beta, r, d, CEN_lon, CEN_lat, ScaleX, ScaleY, frame);
        if (shouldDrawSubFace(subFace)) {
          cacheWriteFaceWIN3D(shape, subFace);
        }
      }
    }

    shape.endShape();
    return shape;
  }

  void cacheWriteFaceWIN3D (PShape shape, FaceVertex[] subFace) {
    int[] sky = this.mixWithSkyColor ? halfSkyColor() : null;

    for (int s = 0; s < subFace.length; s++) {
      int[] tintColor = vertexColor(subFace[s].brightness, sky);

      if (this.displayTexture) {
        shape.tint(tintColor[0], tintColor[1], tintColor[2]);
      } else {
        shape.fill(tintColor[0], tintColor[1], tintColor[2]);
      }

      shape.vertex(
        subFace[s].x * overallScale * WIN3D.scale,
        -subFace[s].y * overallScale * WIN3D.scale,
        subFace[s].z * overallScale * WIN3D.scale,
        subFace[s].u * this.Map.width,
        subFace[s].v * this.Map.height
      );
    }
  }

  void draw () {
    if (!this.displaySurface) return;

    if (!this.win3DCache_isValid()) {
      this.win3DCache = this.build_win3DCache();
      this.win3DCache_recordState();
    }

    WIN3D.graphics.shape(this.win3DCache);

    // Belt-and-braces reset, kept from the original immediate-mode code:
    // tint()/fill() are PGraphics-wide state. A PShape's own per-vertex
    // tint/fill shouldn't leak into WIN3D.graphics's ambient state the way
    // raw immediate-mode calls would have, but nothing else resets this
    // either, and Earth3D.draw() runs right after this - cheap enough to
    // keep rather than rely on that distinction holding.
    WIN3D.graphics.noTint();
    WIN3D.graphics.fill(255);
  }

  // Whether every face in the Alpha row starting at this Alpha (down to
  // Alpha - lat_step) is wholly inside the dark floor, so draw() can skip
  // the whole row without building any of its faces just to throw them
  // away. Only meaningful (and only ever called) when displayShadow is
  // on - a point's sunDot reduces to exactly sin(Alpha) for this grid,
  // independent of Beta (see buildSubFace's own comment on why - its
  // basis is literally built from S), so an entire row is either wholly
  // dark or isn't. Alpha itself (not Alpha - lat_step) is this row's own
  // least-dark edge - sin() is increasing on this range, so if even that
  // edge is already at the floor, the rest of the row, being more
  // negative still, certainly is too. Confirmed by hand against the real
  // compiled app to make exactly the same skip/draw calls, row for row,
  // as the old per-face, post-hoc brightness check did.
  //
  // This checks the same RAW litAmount buildSubFace() starts from, before
  // illuminateDaySide's own sqrt() boost (see its own comment) - that
  // boost still maps 0 to 0, so it never turns a row this considers
  // entirely dark into a visibly lit one. It could, in principle, turn a
  // row with a tiny but nonzero raw litAmount (one this already judges
  // "dark enough to skip") into one whose boosted brightness is a little
  // more than imperceptible - confirmed by hand not to actually happen at
  // this sphere's current lat_step: every discrete Alpha value here lands
  // either exactly on the dark floor or comfortably past 1% litAmount,
  // nothing in between. A much finer lat_step could someday change that.
  boolean rowIsEntirelyDark (float Alpha) {
    float topLitAmount = constrain((funcs.sin_ang(Alpha) + TERMINATOR_SOFTNESS) / (2 * TERMINATOR_SOFTNESS), 0, 1);
    return topLitAmount <= 0.001;
  }

  // One-sided rendering: never the far hemisphere - see draw()'s own
  // comment on why this matters once some faces get skipped outright.
  // Unlike the night-side skip above, this can't be hoisted to the row
  // level: facing depends on F (the station direction), not S, and this
  // grid's own axes are built from S - so, unlike sunDot, a point's
  // facing value genuinely depends on both Alpha and Beta here, not
  // Alpha alone.
  boolean shouldDrawSubFace (FaceVertex[] subFace) {
    float avgFacing = 0;
    for (int s = 0; s < subFace.length; s++) {
      avgFacing += subFace[s].facing;
    }
    avgFacing /= subFace.length;

    return avgFacing > 0;
  }

  FaceVertex[] buildSubFace (float Alpha, float Beta,
                                      float r, float d, float CEN_lon, float CEN_lat, float ScaleX, float ScaleY, SkyFrame frame) {
    FaceVertex[] subFace = new FaceVertex[4];

    float tb = 0;
    float ta = frame.ta;

    for (int s = 0; s < 4; s++) {
      FaceVertex vtx = new FaceVertex();

      float a = Alpha;
      float b = Beta;
      if (s == 2 || s == 3) a -= this.lat_step;
      if (s == 1 || s == 2) b -= this.lon_step;

      // This vertex's own outward unit normal, in world/station frame -
      // everything else below (position, facing, texture, brightness) is
      // derived from this one direction, regardless of which basis built
      // it.
      float ux2, uy2, uz2;

      if (this.displayShadow) {
        // Grid built directly in the Sun-facing (Gright, Gup, S) basis
        // (see SkyFrame's own comment) - Alpha/Beta here parameterize
        // this basis exactly the way the old body-frame pipeline below
        // parameterizes (right, up, forward) = (X axis, Z axis, Y axis)
        // via tb/ta, just aimed at S instead of the celestial pole.
        float gx = funcs.cos_ang(b - 90) * funcs.cos_ang(a);
        float gy = funcs.sin_ang(b - 90) * funcs.cos_ang(a);
        float gz = funcs.sin_ang(a);
        ux2 = gx * frame.Grightx + gy * frame.Gupx + gz * frame.Sx;
        uy2 = gx * frame.Grighty + gy * frame.Gupy + gz * frame.Sy;
        uz2 = gx * frame.Grightz + gy * frame.Gupz + gz * frame.Sz;
      } else {
        // No Sun-relative terminator to align a grid with when phase
        // shading itself is off (displayNightSide never hides anything
        // in that case either - see shouldDrawSubFace()), so this is the
        // original body-frame grid, tilted by station latitude alone
        // (tb/ta) - entirely unaffected by any of the above.
        float x0 = funcs.cos_ang(b - 90) * funcs.cos_ang(a);
        float y0 = funcs.sin_ang(b - 90) * funcs.cos_ang(a);
        float z0 = funcs.sin_ang(a);

        float x1 = x0 * funcs.cos_ang(tb) - y0 * funcs.sin_ang(tb);
        float y1 = x0 * funcs.sin_ang(tb) + y0 * funcs.cos_ang(tb);
        float z1 = z0;

        ux2 = x1;
        uy2 = z1 * funcs.sin_ang(ta) + y1 * funcs.cos_ang(ta);
        uz2 = z1 * funcs.cos_ang(ta) - y1 * funcs.sin_ang(ta);
      }

      // dot(this point's own outward normal, frame.F) - needed by the
      // texture lookup below as its own "forward" axis component, and
      // also by draw()'s one-sided culling (see its own comment) -
      // computed unconditionally either way.
      float compForward = ux2 * frame.Fx + uy2 * frame.Fy + uz2 * frame.Fz;
      vtx.facing = compForward;

      if (this.displayTexture) {
        // Decomposed against frame's (forward, up, right) axes - entirely
        // independent of which basis produced (ux2, uy2, uz2) above: the
        // texture is still locked to F (Earth), never to S (Sun), however
        // the mesh itself is now built.
        float compUp = ux2 * frame.Rupx + uy2 * frame.Rupy + uz2 * frame.Rupz;
        float compRight = ux2 * frame.Rrightx + uy2 * frame.Rrighty + uz2 * frame.Rrightz;

        float lat = funcs.asin_ang(constrain(compUp, -1, 1)) - CEN_lat;
        float lon = Earth3D.unwrapLon(funcs.atan2_ang(-compForward, compRight) + 90 - CEN_lon, 0);
        vtx.u = (lon / ScaleX / LONGITUDE_SPAN + 0.5);
        vtx.v = (-lat / ScaleY / LATITUDE_SPAN + 0.5);
      }

      if (this.displayShadow) {
        // (ux2,uy2,uz2) is this point's own outward surface normal (a
        // sphere's normal is just the direction from its center), in the
        // same frame frame.Sx/Sy/Sz already is - so their dot product is
        // exactly the Lambertian "how directly does this patch face the
        // Sun" term. constrain()+the softness band (rather than a hard
        // >0/<=0 split) avoids a visibly faceted terminator edge within a
        // single grid cell - the grid basis above is what keeps the
        // terminator from cutting diagonally *across* cells in the first
        // place, this is what keeps it smooth *within* one.
        float sunDot = ux2 * frame.Sx + uy2 * frame.Sy + uz2 * frame.Sz;
        float litAmount = constrain((sunDot + TERMINATOR_SOFTNESS) / (2 * TERMINATOR_SOFTNESS), 0, 1);

        if (this.illuminateDaySide) {
          // Brightness is already fully saturated (1.0) everywhere beyond
          // this narrow TERMINATOR_SOFTNESS band - confirmed by hand
          // against the real compiled app: from about 8.6deg past the
          // terminator all the way to the sub-solar point itself, nothing
          // left here to brighten. This is the one place that still can
          // be: a square-root curve leaves litAmount's own two endpoints
          // (0 at the dark edge, 1 at the lit edge) exactly where they
          // were, but lifts everything in between noticeably closer to
          // fully lit (e.g. 0.25 -> 0.5) - a flatter, less steeply-shaded
          // transition. That's also a closer match to how the real
          // Moon's rough, light-scattering surface actually looks from
          // Earth than smooth Lambertian shading does: notably flatter/
          // brighter across its whole visible disk than a plain cosine
          // falloff would suggest, not just right at the sub-solar point.
          litAmount = sqrt(litAmount);
        }

        // DARK_SIDE_AMBIENT's own earthshine floor (its own comment) only
        // makes sense against a lit sky - whenever Sky3D.skyIsBlack() is
        // true (the Sun's below the horizon, or the camera's left the
        // atmosphere entirely - sky3D.pde's own comment), Sky3D.
        // currentFlatColor() is already plain black (nightFlatColor), so
        // the unlit side should go all the way to true black too, not
        // stop at the floor: 0 here, not DARK_SIDE_AMBIENT.
        float ambient = Sky3D.skyIsBlack() ? 0 : DARK_SIDE_AMBIENT;
        vtx.brightness = ambient + (1 - ambient) * litAmount;
      } else {
        vtx.brightness = 1; // fully lit - same as before phase shading existed
      }

      // Scale back out to the sphere's real radius, then move out to
      // lunar distance, in the moon's real current sky direction -
      // exactly -d*frame.F (F is defined as the direction FROM the
      // sphere TOWARD the station, so the sphere's own center, relative
      // to the station, sits at -F).
      vtx.x = r * ux2 - d * frame.Fx;
      vtx.y = r * uy2 - d * frame.Fy;
      vtx.z = r * uz2 - d * frame.Fz;

      subFace[s] = vtx;
    }

    return subFace;
  }

  public void to_XML (XML xml) {    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "displaySurface", this.displaySurface);
    XML_setBoolean(parent, "displayTexture", this.displayTexture);
    XML_setBoolean(parent, "fitInSkyDome", this.fitInSkyDome);
  }

  public void from_XML (XML xml) {    XML parent = xml.getChild(this.CLASS_STAMP);
    this.displaySurface = XML_getBoolean(parent, "displaySurface");
    this.displayTexture = XML_getBoolean(parent, "displayTexture");
    this.fitInSkyDome = XML_getBoolean(parent, "fitInSkyDome");
  }
}

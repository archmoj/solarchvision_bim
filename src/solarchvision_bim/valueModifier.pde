// One method per this.Spinner(...) call in UI_rollout.draw(), so its
// caption, bounds, update flags and (where relevant) OnChange follow-up
// are written exactly once rather than once in draw() and again in
// UI_rollout.registerSpinnerActions(). Call with created == 0 once, at
// registration time, to register the matching command-line action; call
// with created == 1 from UI_rollout.draw() to actually render the
// spinner and get back its (possibly new) value.
//
// The two branches stay independent on purpose: created == 1 never calls
// putValueAction, and created == 0 never calls UI_rollout.Spinner(...).
// Threading OnChange through Spinner(...) itself was tried and reverted:
// onChanged would fire before the caller applies the returned value to
// the field, so a callback re-reading that same field would see the old
// value. Keeping registration and rendering as separate calls avoids
// reintroducing that bug.
class ValueModifier {

  int endDay (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 366; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "End Day";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.endDay,
        (v) -> { STUDY.endDay = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.endDay, s1, s2, s3);
    }
    return out;
  }
  float dayIncrement (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1.0; //start
    float s2 = 183.0; //stop (half of the 366-day generic year)
    float s3 = 0.5; //step

    float out = 0;
    String command = "Day Increment";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.dayIncrement,
        (v) -> { STUDY.dayIncrement = v; },
        s1, s2, s3,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.dayIncrement, s1, s2, s3);
    }
    return out;
  }
  int daysMergedCount (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 183; //stop (half of the 366-day generic year)
    int s3 = 1; //step

    int out = 0;
    String command = "Days Merged Count";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.daysMergedCount,
        (v) -> { STUDY.daysMergedCount = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.daysMergedCount, s1, s2, s3);
    }
    return out;
  }
  float date (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 364; //stop
    float s3 = 1; //step

    float out = 0;
    String command = "Date";
    if (created == 0) {
      putValueAction(command,
        () -> TIME.date,
        (v) -> { TIME.date = v; },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeDate);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, TIME.date, s1, s2, s3);
    }
    return out;
  }
  // The day-of-year offset applied throughout the solar/shadow math (see
  // viewport2D.pde, sun3D.pde, viewport3D.pde, calculate*SolarArray.pde, ...) -
  // distinct from Day/Month/Year below, which describe the calendar date
  // itself. Normally kept in sync with month/day via react.applyTimeChange,
  // but UI_caseBar's "Days" tab also nudges it directly by a delta (see
  // handleDaysClick), independently of month/day - hence its own command.
  int beginDay (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 364; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Begin Day";
    if (created == 0) {
      putValueAction(command,
        () -> (float) TIME.beginDay,
        (v) -> { 
          TIME.beginDay = int(v);
          sync_SHADE_DATE_ANGLE();
        },
        s1, s2, s3,
        u1, u2, u3,
        react.applyBeginDayChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, TIME.beginDay, s1, s2, s3);
    }
    return out;
  }
  int day (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 31; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Day";
    if (created == 0) {
      putValueAction(command,
        () -> (float) TIME.day,
        (v) -> {
          TIME.day = int(v);
          TIME.clampDayToValidRealDate(); // this spinner's own 1..31 range alone can't know TIME.month's actual length
          sync_SHADE_DATE_ANGLE();
        },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, TIME.day, s1, s2, s3);
    }
    return out;
  }
  int month (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 12; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Month";
    if (created == 0) {
      putValueAction(command,
        () -> (float) TIME.month,
        (v) -> {
          TIME.month = int(v);
          TIME.clampDayToValidRealDate(); // the new month may be shorter than TIME.day's current value
          sync_SHADE_DATE_ANGLE();
        },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, TIME.month, s1, s2, s3);
    }
    return out;
  }
  int year (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1953; //start
    int s2 = 2100; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Year";
    if (created == 0) {
      putValueAction(command,
        () -> (float) TIME.year,
        (v) -> {
          TIME.year = int(v);
          TIME.clampDayToValidRealDate(); // Feb 29 only exists if the new year is leap
          sync_SHADE_DATE_ANGLE();
        },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, TIME.year, s1, s2, s3);
    }
    return out;
  }
  // SHADE_HOUR_ANGLE's own direct setter - unlike "Shade Next/Previous
  // Hour" (actions.pde), which only step it by +-1 at a time, this sets
  // it to an exact value in one command - for a command/test/*.svs
  // script that wants a specific hour without counting Shade Next Hour
  // repeats up from SHADE_HOUR_ANGLE's own wall-clock-seeded default
  // (hour(), shadeViewport3D.pde).
  // No UI rollout spinner wired up (the "else" branch below is dead
  // code for now, same as beginDay()'s own - see its own comment) -
  // command-line/script only, same as Begin Day.
  int hour (int created) {
    int u1 = 0; // updateSTUDY - SHADE_HOUR_ANGLE doesn't touch STUDY
    int u2 = 1; // updateWIN3D
    int u3 = 1; // updateWORLD - Tropo3D.i_Map() tracks SHADE_HOUR_ANGLE (see "Shade Next Hour"'s own comment, actions.pde)

    int s1 = SHADE_FIRST_HOUR; //start
    int s2 = SHADE_LAST_HOUR; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Hour";
    if (created == 0) {
      putValueAction(command,
        () -> (float) SHADE_HOUR_ANGLE,
        (v) -> { SHADE_HOUR_ANGLE = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyShadeHourChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, SHADE_HOUR_ANGLE, s1, s2, s3);
    }
    return out;
  }
  int startHour (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 23; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Start Hour";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.startHour,
        (v) -> { STUDY.startHour = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.startHour, s1, s2, s3);
    }
    return out;
  }
  int endHour (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 23; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "End Hour";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.endHour,
        (v) -> { STUDY.endHour = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.endHour, s1, s2, s3);
    }
    return out;
  }
  int sampleYearStart (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Year Start";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleYearStart,
        (v) -> { sampleYearStart = int(v); },
        () -> (float) (climateEngineeringStart), () -> (float) (climateArchiveEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleYearStart, climateEngineeringStart, climateArchiveEnd, 1);
    }
    return out;
  }
  int sampleYearEnd (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Year End";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleYearEnd,
        (v) -> { sampleYearEnd = int(v); },
        () -> (float) (climateEngineeringStart), () -> (float) (climateArchiveEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleYearEnd, climateEngineeringStart, climateArchiveEnd, 1);
    }
    return out;
  }
  int sampleMemberStart (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Member Start";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleMemberStart,
        (v) -> { sampleMemberStart = int(v); },
        () -> (float) (ensembleForecastStart), () -> (float) (ensembleForecastEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleMemberStart, ensembleForecastStart, ensembleForecastEnd, 1);
    }
    return out;
  }
  int sampleMemberEnd (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Member End";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleMemberEnd,
        (v) -> { sampleMemberEnd = int(v); },
        () -> (float) (ensembleForecastStart), () -> (float) (ensembleForecastEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleMemberEnd, ensembleForecastStart, ensembleForecastEnd, 1);
    }
    return out;
  }
  int sampleStationStart (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Station Start";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleStationStart,
        (v) -> { sampleStationStart = int(v); },
        () -> (float) (ensembleObservationStart), () -> (float) (ensembleObservationEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleStationStart, ensembleObservationStart, ensembleObservationEnd, 1);
    }
    return out;
  }
  int sampleStationEnd (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sample Station End";
    if (created == 0) {
      putValueAction(command,
        () -> (float) sampleStationEnd,
        (v) -> { sampleStationEnd = int(v); },
        () -> (float) (ensembleObservationStart), () -> (float) (ensembleObservationEnd), 1,
        u1, u2, u3,
        react.applyCaseBarAndBake);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, sampleStationEnd, ensembleObservationStart, ensembleObservationEnd, 1);
    }
    return out;
  }
  int ensembleObservationMaxDays (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 31; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Ensemble Observation Max Days";
    if (created == 0) {
      putValueAction(command,
        () -> (float) ensembleObservationMaxDays,
        (v) -> { ensembleObservationMaxDays = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, ensembleObservationMaxDays, s1, s2, s3);
    }
    return out;
  }
  int skyScenarioSetting (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 4; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Sky Scenario Setting";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.skyScenarioSetting,
        (v) -> { STUDY.skyScenarioSetting = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.skyScenarioSetting, s1, s2, s3);
    }
    return out;
  }
  int temporalFilterSetting (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Temporal Filter Setting";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.temporalFilterSetting,
        (v) -> { STUDY.temporalFilterSetting = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.temporalFilterSetting, s1, s2, s3);
    }
    return out;
  }
  // double, not float, like every other Spinner-backed field here - see
  // xmlHelpers.pde's XML_setLatLon header comment for why these two
  // alone need that, and uiRollout.pde's SpinnerDouble for the GUI-
  // spinner half of the fix this relies on (s3/s4 merge into one
  // roundStep there - see SpinnerDouble's own comment on why a separate
  // display-only round step is no longer needed once nothing narrows v
  // to float on an unchanged frame).
  double locationLatitude (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    double s1 = -85; //start
    double s2 = 85; //stop
    double s3 = 0.0001; //step

    double out = 0;
    String command = "Location Latitude";
    if (created == 0) {
      putValueActionDouble(command,
        () -> locationLatitude,
        (v) -> { STATION.setLatitude(v); update_station(0); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.SpinnerDouble(X_control, Y_control, u1, u2, u3, command, locationLatitude, s1, s2, s3);
    }
    return out;
  }
  double locationLongitude (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    double s1 = -180; //start
    double s2 = 180; //stop
    double s3 = 0.0001; //step

    double out = 0;
    String command = "Location Longitude";
    if (created == 0) {
      putValueActionDouble(command,
        () -> locationLongitude,
        (v) -> { STATION.setLongitude(v); update_station(0); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.SpinnerDouble(X_control, Y_control, u1, u2, u3, command, locationLongitude, s1, s2, s3);
    }
    return out;
  }
  int climateTypicalYearDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Climate Typical Year Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WORLD.climateTypicalYearDisplayAll,
        (v) -> { WORLD.climateTypicalYearDisplayAll = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateTypicalYearDisplayAll, s1, s2, s3);
    }
    return out;
  }
  boolean climateTypicalYearDisplayNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    boolean out = false;
    String command = "Climate Typical Year Display Near";
    if (created == 0) {
      putValueAction(command,
        () -> (WORLD.climateTypicalYearDisplayNear ? 1f : 0f),
        (v) -> { WORLD.climateTypicalYearDisplayNear = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateTypicalYearDisplayNear);
    }
    return out;
  }
  int climateEngineeringDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Climate Engineering Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WORLD.climateEngineeringDisplayAll,
        (v) -> { WORLD.climateEngineeringDisplayAll = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateEngineeringDisplayAll, s1, s2, s3);
    }
    return out;
  }
  boolean climateEngineeringDisplayNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    boolean out = false;
    String command = "Climate Engineering Display Near";
    if (created == 0) {
      putValueAction(command,
        () -> (WORLD.climateEngineeringDisplayNear ? 1f : 0f),
        (v) -> { WORLD.climateEngineeringDisplayNear = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateEngineeringDisplayNear);
    }
    return out;
  }
  int climateArchiveDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Climate Archive Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WORLD.climateArchiveDisplayAll,
        (v) -> { WORLD.climateArchiveDisplayAll = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateArchiveDisplayAll, s1, s2, s3);
    }
    return out;
  }
  boolean climateArchiveDisplayNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    boolean out = false;
    String command = "Climate Archive Display Near";
    if (created == 0) {
      putValueAction(command,
        () -> (WORLD.climateArchiveDisplayNear ? 1f : 0f),
        (v) -> { WORLD.climateArchiveDisplayNear = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.climateArchiveDisplayNear);
    }
    return out;
  }
  int ensembleObservationDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Ensemble Observation Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WORLD.ensembleObservationDisplayAll,
        (v) -> { WORLD.ensembleObservationDisplayAll = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.ensembleObservationDisplayAll, s1, s2, s3);
    }
    return out;
  }
  boolean ensembleObservationDisplayNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    boolean out = false;
    String command = "Ensemble Observation Display Near";
    if (created == 0) {
      putValueAction(command,
        () -> (WORLD.ensembleObservationDisplayNear ? 1f : 0f),
        (v) -> { WORLD.ensembleObservationDisplayNear = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.ensembleObservationDisplayNear);
    }
    return out;
  }
  int naefsForecastDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "NAEFS Forecast Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WORLD.naefsForecastDisplayAll,
        (v) -> { WORLD.naefsForecastDisplayAll = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.naefsForecastDisplayAll, s1, s2, s3);
    }
    return out;
  }
  boolean naefsForecastDisplayNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 1; // updateWORLD

    boolean out = false;
    String command = "NAEFS Forecast Display Near";
    if (created == 0) {
      putValueAction(command,
        () -> (WORLD.naefsForecastDisplayNear ? 1f : 0f),
        (v) -> { WORLD.naefsForecastDisplayNear = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WORLD.naefsForecastDisplayNear);
    }
    return out;
  }
  boolean addToLastGroup (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Add To Last Group";
    if (created == 0) {
      putValueAction(command,
        () -> (addToLastGroup ? 1f : 0f),
        (v) -> { addToLastGroup = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, addToLastGroup);
    }
    return out;
  }
  int creatorMaterial (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 8; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Material";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorMaterial,
        (v) -> { User3D.creatorMaterial = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorMaterial, s1, s2, s3);
    }
    return out;
  }
  int creatorTessellation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 6; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Tessellation";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorTessellation,
        (v) -> { User3D.creatorTessellation = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTessellation, s1, s2, s3);
    }
    return out;
  }
  int creatorLayer (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 16; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Layer";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorLayer,
        (v) -> { User3D.creatorLayer = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorLayer, s1, s2, s3);
    }
    return out;
  }
  int creatorVisibility (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Visibility";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorVisibility,
        (v) -> { User3D.creatorVisibility = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorVisibility, s1, s2, s3);
    }
    return out;
  }
  int creatorWeight (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -20; //start
    int s2 = 20; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Weight";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorWeight,
        (v) -> { User3D.creatorWeight = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorWeight, s1, s2, s3);
    }
    return out;
  }
  int creatorClosed (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Closed";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorClosed,
        (v) -> { User3D.creatorClosed = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorClosed, s1, s2, s3);
    }
    return out;
  }
  float creatorOrientation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 360; //stop
    float s3 = 1; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Creator Orientation";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorOrientation,
        (v) -> { User3D.creatorOrientation = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorOrientation, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorLength (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -100.0; //start
    float s2 = 1000.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Creator Length";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorLength,
        (v) -> { User3D.creatorLength = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorLength, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorWidth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -100.0; //start
    float s2 = 1000.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Creator Width";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorWidth,
        (v) -> { User3D.creatorWidth = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorWidth, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorHeight (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -100.0; //start
    float s2 = 1000.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Creator Height";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorHeight,
        (v) -> { User3D.creatorHeight = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorHeight, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorVolume (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 1000000000; //stop
    float s3 = 1; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Creator Volume";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorVolume,
        (v) -> { User3D.creatorVolume = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorVolume, s1, s2, s3, s4);
    }
    return out;
  }
  int creatorSnapModeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Snap Mode Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorSnapModeIndex,
        (v) -> { User3D.creatorSnapModeIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSnapModeIndex, s1, s2, s3);
    }
    return out;
  }
  int creatorSphereDegree (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 5; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Sphere Degree";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorSphereDegree,
        (v) -> { User3D.creatorSphereDegree = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSphereDegree, s1, s2, s3);
    }
    return out;
  }
  int creatorCylinderDegree (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 3; //start
    int s2 = 36; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Cylinder Degree";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorCylinderDegree,
        (v) -> { User3D.creatorCylinderDegree = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCylinderDegree, s1, s2, s3);
    }
    return out;
  }
  int creatorConeDegree (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 3; //start
    int s2 = 36; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Cone Degree";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorConeDegree,
        (v) -> { User3D.creatorConeDegree = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorConeDegree, s1, s2, s3);
    }
    return out;
  }
  int creatorPolygonDegree (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 3; //start
    int s2 = 36; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Polygon Degree";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorPolygonDegree,
        (v) -> { User3D.creatorPolygonDegree = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorPolygonDegree, s1, s2, s3);
    }
    return out;
  }
  int creatorParametricTypeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 18; //stop - bumped from 6 to 7 when Torus (n=7) joined the preset list, then to 8 when Hyperbolic Disc (n=8) did, then to 9 when Paraboloid Dome (n=9) did, then to 10 when Hyperboloid of Revolution (n=10) did, then to 11 when Helicoid (n=11) did, then to 12 when Catenoid (n=12) did, then to 13 when Conoid (n=13) did, then to 14 when Tractricoid (n=14) did, then to 15 when Monkey Saddle (n=15) did, then to 16 when Scherk's Surface (n=16) did, then to 17 when Dini's Surface (n=17) did, then to 18 when Seashell (n=18) did
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Parametric Type Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorParametricTypeIndex,
        (v) -> { User3D.creatorParametricTypeIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorParametricTypeIndex, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusOuterRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==7 (Torus) in add_ParametricSurface reads this at all -
    // the ring's own farthest reach from center. Replaces the old
    // creatorTorusRatio (minor:major ratio) with the two radii
    // directly - clamped again there (outer kept above inner), but
    // kept positive here too so the spinner itself never shows a
    // value that would silently get clamped out from under the
    // person's feet.
    float s1 = 0.01; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Torus Outer Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusOuterRadius,
        (v) -> { User3D.creatorTorusOuterRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusOuterRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusInnerRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==7 (Torus) in add_ParametricSurface reads this at all -
    // the ring's own hole edge, the closest the tube ever comes to
    // center. 0 is a valid, meaningful value here (a torus whose hole
    // has shrunk to a point) - see creatorTorusOuterRadius above for
    // the rest of this pair's own reasoning.
    float s1 = 0; //start
    float s2 = 9.9; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Torus Inner Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusInnerRadius,
        (v) -> { User3D.creatorTorusInnerRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusInnerRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorParaboloidDomeDepthScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==9 (Paraboloid Dome) in add_ParametricSurface reads this -
    // widens or narrows the apex-to-rim spread; the apex height is
    // derived from it so the rim always lands at z=0 regardless of what
    // this is set to.
    float s1 = 0.1; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Paraboloid Dome Depth Scale";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorParaboloidDomeDepthScale,
        (v) -> { User3D.creatorParaboloidDomeDepthScale = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorParaboloidDomeDepthScale, s1, s2, s3);
    }
    return out;
  }
  float creatorHyperboloidHeightScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==10 (Hyperboloid of Revolution) reads this - stretches the
    // height domain before the hyperbola's own radius formula sees it,
    // shrinking the waist's proportion of the open ends without
    // touching the waist radius itself.
    float s1 = 0.1; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Hyperboloid Height Scale";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorHyperboloidHeightScale,
        (v) -> { User3D.creatorHyperboloidHeightScale = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorHyperboloidHeightScale, s1, s2, s3);
    }
    return out;
  }
  float creatorHelicoidTurns (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==11 (Helicoid) reads this - how many full turns the ramp
    // winds through across its own -1..1 height range.
    float s1 = 0.5; //start
    float s2 = 10; //stop
    float s3 = 0.5; //step

    float out = 0;
    String command = "Creator Helicoid Turns";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorHelicoidTurns,
        (v) -> { User3D.creatorHelicoidTurns = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorHelicoidTurns, s1, s2, s3);
    }
    return out;
  }
  float creatorCatenoidHeightScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==12 (Catenoid) reads this - same role as
    // creatorHyperboloidHeightScale above, kept as its own independent
    // field so editing one shape's spinner never silently changes the
    // other's.
    float s1 = 0.1; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Catenoid Height Scale";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCatenoidHeightScale,
        (v) -> { User3D.creatorCatenoidHeightScale = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCatenoidHeightScale, s1, s2, s3);
    }
    return out;
  }
  float creatorTractricoidTMax (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==14 (Tractricoid) reads this - how far the tractrix
    // parameter runs before the remapped v (-1..1) stops; larger values
    // pinch the narrow end in further.
    float s1 = 0.1; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Tractricoid T Max";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTractricoidTMax,
        (v) -> { User3D.creatorTractricoidTMax = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTractricoidTMax, s1, s2, s3);
    }
    return out;
  }
  float creatorScherkHalfWidth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==16 (Scherk's Surface) reads this - how far u/v's own
    // -1..1 domain is remapped, in radians, before cos() sees it.
    // Clamped shy of PI/2 (~1.5708) here too, same as add_
    // ParametricSurface's own comment on why the true pole is avoided -
    // right at or past it, cos() hits zero and z blows up to
    // +-infinity.
    float s1 = 0.05; //start
    float s2 = 1.5; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Scherk Half Width";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorScherkHalfWidth,
        (v) -> { User3D.creatorScherkHalfWidth = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorScherkHalfWidth, s1, s2, s3);
    }
    return out;
  }
  float creatorDiniTMax (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==17 (Dini's Surface) reads this - same role as
    // creatorTractricoidTMax above, kept as its own independent field.
    float s1 = 0.1; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Dini T Max";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorDiniTMax,
        (v) -> { User3D.creatorDiniTMax = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorDiniTMax, s1, s2, s3);
    }
    return out;
  }
  float creatorDiniTwistPitch (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==17 (Dini's Surface) reads this - how much z rises per
    // radian of theta, on top of the untwisted pseudosphere height. 0
    // collapses it back to a plain n==14 Tractricoid profile.
    float s1 = 0; //start
    float s2 = 2; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Dini Twist Pitch";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorDiniTwistPitch,
        (v) -> { User3D.creatorDiniTwistPitch = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorDiniTwistPitch, s1, s2, s3);
    }
    return out;
  }
  float creatorSeashellTurns (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==18 (Seashell) reads this - how many full turns the spiral
    // winds through across its own -1..1 domain.
    float s1 = 0.5; //start
    float s2 = 10; //stop
    float s3 = 0.5; //step

    float out = 0;
    String command = "Creator Seashell Turns";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSeashellTurns,
        (v) -> { User3D.creatorSeashellTurns = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSeashellTurns, s1, s2, s3);
    }
    return out;
  }
  float creatorSeashellGrowth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==18 (Seashell) reads this - the log-spiral's own curvature:
    // how convex the ramp from the pointed apex (u=-1, where the ring
    // and tube both shrink to 0) up to the full-size opening (u=+1,
    // creatorSeashellOuterRadius/InnerRadius below) is. No longer tied
    // to the shell's own final size - that's the two radii's job now.
    // Kept comfortably above 1 - at exactly 1 the ramp is a plain linear
    // one (its own special case below, not a crash), and below 1 the
    // spiral would shrink on its way out instead of growing.
    float s1 = 1.01; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Seashell Growth";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSeashellGrowth,
        (v) -> { User3D.creatorSeashellGrowth = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSeashellGrowth, s1, s2, s3);
    }
    return out;
  }
  float creatorSeashellHeightScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==18 (Seashell) reads this - how much the spiral climbs in
    // z, scaled by the same 0 (apex) .. 1 (opening) ramp as the radii
    // below. 0 flattens the shell back into a flat spiral disk. Range
    // brought back down from 0..8 - this field's own default (0.76) is
    // much smaller now that it's scaled by the ramp's full 0..1 range
    // instead of the old (R-1) term's own tiny range (growth-1), so the
    // same headroom around the default needs a finer step to match.
    float s1 = 0; //start
    float s2 = 3; //stop
    float s3 = 0.02; //step

    float out = 0;
    String command = "Creator Seashell Height Scale";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSeashellHeightScale,
        (v) -> { User3D.creatorSeashellHeightScale = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSeashellHeightScale, s1, s2, s3);
    }
    return out;
  }
  float creatorSeashellOuterRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==18 (Seashell) reads this - the ring's own farthest reach
    // from center, reached at the outermost coil (u=+1, the opening);
    // ramped down to 0 at the apex (u=-1). Same role
    // creatorTorusOuterRadius plays for n==7 Torus, just evaluated at
    // the spiral's own far end rather than held constant. Replaces the
    // old creatorSeashellTubeRatio (a centerline-radius fraction that
    // never reached 0, so the apex was a small ring, not a point).
    float s1 = 0.01; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Seashell Outer Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSeashellOuterRadius,
        (v) -> { User3D.creatorSeashellOuterRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSeashellOuterRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorSeashellInnerRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==18 (Seashell) reads this - the ring's own hole edge at
    // the outermost coil (u=+1); ramped down to 0 at the apex (u=-1)
    // together with creatorSeashellOuterRadius above, the same way
    // creatorTorusInnerRadius pairs with creatorTorusOuterRadius for
    // n==7 Torus. 0 is a valid, meaningful value here too (the opening
    // itself closing to a point, same "horn" case as Torus's own).
    float s1 = 0; //start
    float s2 = 9.9; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Seashell Inner Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSeashellInnerRadius,
        (v) -> { User3D.creatorSeashellInnerRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSeashellInnerRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorDomeFrequency (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==1 (Dome Surface) reads this - the cosine frequency
    // multiplier on both u and v, controlling how many ripples appear
    // across the same -1..1 domain. 0.5 (the old hardcoded default)
    // produces exactly one bulge; higher values add more.
    float s1 = 0.1; //start
    float s2 = 5; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Dome Frequency";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorDomeFrequency,
        (v) -> { User3D.creatorDomeFrequency = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorDomeFrequency, s1, s2, s3);
    }
    return out;
  }
  float creatorEggCrateAmplitude (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==2 (Egg-Crate Surface) reads this - a straight scale on the
    // bump/dip height. 0 flattens the surface back to a plain flat grid.
    float s1 = 0; //start
    float s2 = 5; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Egg Crate Amplitude";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorEggCrateAmplitude,
        (v) -> { User3D.creatorEggCrateAmplitude = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorEggCrateAmplitude, s1, s2, s3);
    }
    return out;
  }
  float creatorMonkeySaddleCoefficient (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==15 (Monkey Saddle) reads this - the u*v^2 term's own
    // coefficient (z = u^3 - coefficient*u*v^2). 0 collapses it back to
    // a plain u^3 ripple, with no saddle valleys/ridges at all.
    float s1 = 0; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Monkey Saddle Coefficient";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorMonkeySaddleCoefficient,
        (v) -> { User3D.creatorMonkeySaddleCoefficient = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorMonkeySaddleCoefficient, s1, s2, s3);
    }
    return out;
  }
  float creatorConoidLineY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==13 (Conoid) reads this - the straight rail's own y
    // position (south side). Independent of creatorConoidArchY below,
    // so the rail and arch can be moved to an asymmetric separation,
    // not just the old fixed -1/+1 pair.
    float s1 = -10; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Conoid Line Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorConoidLineY,
        (v) -> { User3D.creatorConoidLineY = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorConoidLineY, s1, s2, s3);
    }
    return out;
  }
  float creatorConoidArchY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==13 (Conoid) reads this - the vertical arch's own y
    // position (north side). Independent of creatorConoidLineY above.
    float s1 = -10; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Creator Conoid Arch Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorConoidArchY,
        (v) -> { User3D.creatorConoidArchY = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorConoidArchY, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusKnotP (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==19 (Torus Knot) reads this - how many times the knot
    // winds around the main (toroidal) axis. Stored as a float (same
    // "no separate int-only spinner type needed" treatment as every
    // other knob here) but meant to be used as a whole number - non-
    // integer values still produce a valid, if less recognizably
    // "knot-like", open spiral instead of a closed knot.
    float s1 = 1; //start
    float s2 = 12; //stop
    float s3 = 1; //step

    float out = 0;
    String command = "Creator Torus Knot P";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusKnotP,
        (v) -> { User3D.creatorTorusKnotP = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusKnotP, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusKnotQ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==19 (Torus Knot) reads this - how many times the knot
    // winds through the hole (poloidal), paired with creatorTorusKnotP
    // above - (p,q)=(2,3) is the classic trefoil knot.
    float s1 = 1; //start
    float s2 = 12; //stop
    float s3 = 1; //step

    float out = 0;
    String command = "Creator Torus Knot Q";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusKnotQ,
        (v) -> { User3D.creatorTorusKnotQ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusKnotQ, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusKnotOuterRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==19 (Torus Knot) reads this - the knot's own centerline
    // path's farthest reach from the main axis, same role
    // creatorTorusOuterRadius plays for n==7 Torus's own ring.
    float s1 = 0.01; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Torus Knot Outer Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusKnotOuterRadius,
        (v) -> { User3D.creatorTorusKnotOuterRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusKnotOuterRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusKnotInnerRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==19 (Torus Knot) reads this - the knot's own centerline
    // path's closest approach to the main axis, same role
    // creatorTorusInnerRadius plays for n==7 Torus. 0 is valid here too
    // (the path's own wobble reaches all the way to the main axis).
    float s1 = 0; //start
    float s2 = 9.9; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Torus Knot Inner Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusKnotInnerRadius,
        (v) -> { User3D.creatorTorusKnotInnerRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusKnotInnerRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorTorusKnotTubeRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==19 (Torus Knot) reads this - the actual solid thickness
    // of the knotted strand itself, independent of
    // creatorTorusKnotOuterRadius/InnerRadius above (those describe the
    // path the tube is swept along, not the tube itself).
    float s1 = 0.01; //start
    float s2 = 5; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Creator Torus Knot Tube Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorTorusKnotTubeRadius,
        (v) -> { User3D.creatorTorusKnotTubeRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorTorusKnotTubeRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorSupertoroidOuterRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==20 (Supertoroid) reads this - same role
    // creatorTorusOuterRadius plays for n==7 Torus.
    float s1 = 0.01; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Supertoroid Outer Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSupertoroidOuterRadius,
        (v) -> { User3D.creatorSupertoroidOuterRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSupertoroidOuterRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorSupertoroidInnerRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==20 (Supertoroid) reads this - same role
    // creatorTorusInnerRadius plays for n==7 Torus. 0 is a valid,
    // meaningful value here too (a horn-shaped supertoroid).
    float s1 = 0; //start
    float s2 = 9.9; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Supertoroid Inner Radius";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSupertoroidInnerRadius,
        (v) -> { User3D.creatorSupertoroidInnerRadius = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSupertoroidInnerRadius, s1, s2, s3);
    }
    return out;
  }
  float creatorSupertoroidTubeRoundness (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==20 (Supertoroid) reads this - the tube (minor/cross-
    // section) profile's own superellipse exponent. 1 is a plain circle
    // (reduces exactly to n==7 Torus's own tube), below 1 squares the
    // tube off, above 1 pinches it toward a 4-pointed star. Kept well
    // above 0 here too - create3D.pde's own branch clamps it again
    // (0 or below is undefined for a zero base raised to a non-positive
    // power), so this just keeps the spinner itself from ever showing a
    // value that would silently get clamped out from under the
    // person's feet.
    float s1 = 0.05; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Supertoroid Tube Roundness";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSupertoroidTubeRoundness,
        (v) -> { User3D.creatorSupertoroidTubeRoundness = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSupertoroidTubeRoundness, s1, s2, s3);
    }
    return out;
  }
  float creatorSupertoroidRingRoundness (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==20 (Supertoroid) reads this - the ring (major/toroidal)
    // profile's own superellipse exponent, same roles as
    // creatorSupertoroidTubeRoundness above, applied to the ring's own
    // footprint instead of the tube's cross-section.
    float s1 = 0.05; //start
    float s2 = 10; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Supertoroid Ring Roundness";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSupertoroidRingRoundness,
        (v) -> { User3D.creatorSupertoroidRingRoundness = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSupertoroidRingRoundness, s1, s2, s3);
    }
    return out;
  }
  float creatorEnneperExtent (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Only n==21 (Enneper Surface) reads this - how far the classic
    // unbounded Enneper-Weierstrass parameters are allowed to run
    // before being remapped onto this shape's own -1..1 u/v domain.
    // Small values stay a gentle saddle, larger values (beyond roughly
    // 1.5) fold into the self-intersecting ruffles the surface is known
    // for.
    float s1 = 0.01; //start
    float s2 = 5; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Creator Enneper Extent";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorEnneperExtent,
        (v) -> { User3D.creatorEnneperExtent = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorEnneperExtent, s1, s2, s3);
    }
    return out;
  }
  int creatorParametricStepsU (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // Shared across every add_ParametricSurface preset (n=0..7, Torus
    // included) - a generic u-direction grid-resolution control, not a
    // per-shape one, same as creatorTorusOuterRadius/creatorTorusInnerRadius
    // above being read only by n==7 but living as their own fields
    // regardless of which preset is selected.
    int s1 = 3; //start
    int s2 = 120; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Parametric Steps U";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorParametricStepsU,
        (v) -> { User3D.creatorParametricStepsU = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorParametricStepsU, s1, s2, s3);
    }
    return out;
  }
  int creatorParametricStepsV (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // v-direction counterpart to creatorParametricStepsU above - see its
    // own comment.
    int s1 = 3; //start
    int s2 = 120; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Parametric Steps V";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorParametricStepsV,
        (v) -> { User3D.creatorParametricStepsV = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorParametricStepsV, s1, s2, s3);
    }
    return out;
  }
  int creatorPersonTypeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Creator Person Type Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorPersonTypeIndex,
        (v) -> { User3D.creatorPersonTypeIndex = int(v); },
        () -> (float) (0), () -> (float) (PEOPLE_KIND.fileCount), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorPersonTypeIndex, 0, PEOPLE_KIND.fileCount, 1);
    }
    return out;
  }
  int creatorPlantTypeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Creator Plant Type Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorPlantTypeIndex,
        (v) -> { User3D.creatorPlantTypeIndex = int(v); },
        () -> (float) (0), () -> (float) (TREES_KIND.fileCount), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorPlantTypeIndex, 0, TREES_KIND.fileCount, 1);
    }
    return out;
  }
  float modifierOpeningDepth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -10; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Opening Depth";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierOpeningDepth,
        (v) -> { User3D.modifierOpeningDepth = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierOpeningDepth, s1, s2, s3);
    }
    return out;
  }
  float modifierOpeningArea (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 1; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Modifier Opening Area";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierOpeningArea,
        (v) -> { User3D.modifierOpeningArea = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierOpeningArea, s1, s2, s3);
    }
    return out;
  }
  float modifierOpeningDeviation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 1; //stop
    float s3 = 0.05; //step

    float out = 0;
    String command = "Modifier Opening Deviation";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierOpeningDeviation,
        (v) -> { User3D.modifierOpeningDeviation = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierOpeningDeviation, s1, s2, s3);
    }
    return out;
  }
  int modifierTessellateRows (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 100; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Modifier Tessellate Rows";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.modifierTessellateRows,
        (v) -> { User3D.modifierTessellateRows = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierTessellateRows, s1, s2, s3);
    }
    return out;
  }
  int modifierTessellateColumns (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 100; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Modifier Tessellate Columns";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.modifierTessellateColumns,
        (v) -> { User3D.modifierTessellateColumns = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierTessellateColumns, s1, s2, s3);
    }
    return out;
  }
  float tileEdgeSize (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.01; //start
    float s2 = 25; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Tile Edge Size";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.tileEdgeSize,
        (v) -> { User3D.tileEdgeSize = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.tileEdgeSize, s1, s2, s3);
    }
    return out;
  }
  float tileRotation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Tile Rotation";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.tileRotation,
        (v) -> { User3D.tileRotation = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.tileRotation, s1, s2, s3);
    }
    return out;
  }
  float tileStarSpikeAngle (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    // 0 is the disabled sentinel; moving either side of 0 enables the
    // star transform with that side's own spikes left at the tile's own
    // corners (positive) or at the middle of each edge (negative) - see
    // appendStarTransform_UV()'s own comment. Either side's own 0-
    // adjacent end (±0) is the sharpest valid star for whichever tile
    // shape this lands on, and the generous far end on both sides
    // (±170) is never actually reached by every shape - a shape with a
    // shallow floor (e.g. a triangle's 120 deg) clamps its own usable
    // range well below that, same as appendStarTransform_UV() clamps the
    // resulting notch angle to 180 deg (no star) - see that function's
    // own comment.
    float s1 = -170; //start
    float s2 = 170; //stop
    float s3 = 0.5; //step

    float out = 0;
    String command = "Tile Star Spike Angle";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.tileStarSpikeAngle,
        (v) -> { User3D.tileStarSpikeAngle = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.tileStarSpikeAngle, s1, s2, s3);
    }
    return out;
  }
  float modifierOffsetAmount (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 25; //stop
    float s3 = 0.001; //step

    float out = 0;
    String command = "Modifier Offset Amount";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierOffsetAmount,
        (v) -> { User3D.modifierOffsetAmount = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierOffsetAmount, s1, s2, s3);
    }
    return out;
  }
  float modifierInsetDepth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 25; //stop
    float s3 = 0.001; //step

    float out = 0;
    String command = "Modifier Inset Depth";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierInsetDepth,
        (v) -> { User3D.modifierInsetDepth = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierInsetDepth, s1, s2, s3);
    }
    return out;
  }
  float modifierRelaxAmount (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 1; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Relax Amount";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierRelaxAmount,
        (v) -> { User3D.modifierRelaxAmount = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierRelaxAmount, s1, s2, s3);
    }
    return out;
  }
  float modifierSkewXY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -5; //start
    float s2 = 5; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Skew XY";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierSkewXY,
        (v) -> { User3D.modifierSkewXY = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierSkewXY, s1, s2, s3);
    }
    return out;
  }
  float modifierSkewXZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -5; //start
    float s2 = 5; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Skew XZ";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierSkewXZ,
        (v) -> { User3D.modifierSkewXZ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierSkewXZ, s1, s2, s3);
    }
    return out;
  }
  float modifierSkewYZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -5; //start
    float s2 = 5; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Skew YZ";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierSkewYZ,
        (v) -> { User3D.modifierSkewYZ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierSkewYZ, s1, s2, s3);
    }
    return out;
  }
  float modifierTwistX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Twist X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierTwistX,
        (v) -> { User3D.modifierTwistX = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierTwistX, s1, s2, s3);
    }
    return out;
  }
  float modifierTwistY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Twist Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierTwistY,
        (v) -> { User3D.modifierTwistY = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierTwistY, s1, s2, s3);
    }
    return out;
  }
  float modifierTwistZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Twist Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierTwistZ,
        (v) -> { User3D.modifierTwistZ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierTwistZ, s1, s2, s3);
    }
    return out;
  }
  float modifierBendXY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Bend XY";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierBendXY,
        (v) -> { User3D.modifierBendXY = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierBendXY, s1, s2, s3);
    }
    return out;
  }
  float modifierBendXZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Bend XZ";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierBendXZ,
        (v) -> { User3D.modifierBendXZ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierBendXZ, s1, s2, s3);
    }
    return out;
  }
  float modifierBendYZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Bend YZ";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierBendYZ,
        (v) -> { User3D.modifierBendYZ = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierBendYZ, s1, s2, s3);
    }
    return out;
  }
  float modifierPassiveSolarTouchStep (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 2; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Passive Solar Touch Step";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierPassiveSolarTouchStep,
        (v) -> { User3D.modifierPassiveSolarTouchStep = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierPassiveSolarTouchStep, s1, s2, s3);
    }
    return out;
  }
  float modifierPassiveSolarTouchAngle (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 90; //stop
    float s3 = 0.1; //step

    float out = 0;
    String command = "Modifier Passive Solar Touch Angle";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierPassiveSolarTouchAngle,
        (v) -> { User3D.modifierPassiveSolarTouchAngle = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierPassiveSolarTouchAngle, s1, s2, s3);
    }
    return out;
  }
  float modifierPassiveSolarInsetDepth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 25; //stop
    float s3 = 0.001; //step

    float out = 0;
    String command = "Modifier Passive Solar Inset Depth";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierPassiveSolarInsetDepth,
        (v) -> { User3D.modifierPassiveSolarInsetDepth = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierPassiveSolarInsetDepth, s1, s2, s3);
    }
    return out;
  }
  float modifierPassiveSolarInsetStep (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 2; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Passive Solar Inset Step";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierPassiveSolarInsetStep,
        (v) -> { User3D.modifierPassiveSolarInsetStep = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierPassiveSolarInsetStep, s1, s2, s3);
    }
    return out;
  }
  float modifierWeldThreshold (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 10; //stop
    float s3 = 0.001; //step

    float out = 0;
    String command = "Modifier Weld Threshold";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierWeldThreshold,
        (v) -> { User3D.modifierWeldThreshold = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierWeldThreshold, s1, s2, s3);
    }
    return out;
  }
  float modifierCorrugateBumpAmount (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -2; //start - a FRACTION of each vertex's own local quad size, not a world-unit offset (see corrugateFaces_Selection()'s own comment), so the range only needs to stay sane multiples of "one local quad", not the model's absolute scale
    float s2 = 2; //stop
    float s3 = 0.01; //step

    float out = 0;
    String command = "Modifier Corrugate Bump Amount";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.modifierCorrugateBumpAmount,
        (v) -> { User3D.modifierCorrugateBumpAmount = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.modifierCorrugateBumpAmount, s1, s2, s3);
    }
    return out;
  }
  float softSelectionFalloffPower (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8.0; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Soft Selection Falloff Power";
    if (created == 0) {
      putValueAction(command,
        () -> Select3D.softSelectionFalloffPower,
        (v) -> { Select3D.softSelectionFalloffPower = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.softSelectionChanged);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.softSelectionFalloffPower, s1, s2, s3, s4);
    }
    return out;
  }
  float softSelectionFalloffRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.01; //start
    float s2 = 100; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Soft Selection Falloff Radius";
    if (created == 0) {
      putValueAction(command,
        () -> Select3D.softSelectionFalloffRadius,
        (v) -> { Select3D.softSelectionFalloffRadius = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.softSelectionChanged);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.softSelectionFalloffRadius, s1, s2, s3, s4);
    }
    return out;
  }
  int positionVectorIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 3; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Position Vector Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.positionVectorIndex,
        (v) -> { Select3D.positionVectorIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.positionVectorIndex, s1, s2, s3);
    }
    return out;
  }
  int rotationVectorIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Rotation Vector Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.rotationVectorIndex,
        (v) -> { Select3D.rotationVectorIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.rotationVectorIndex, s1, s2, s3);
    }
    return out;
  }
  int scaleVectorIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 3; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Scale Vector Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.scaleVectorIndex,
        (v) -> { Select3D.scaleVectorIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.scaleVectorIndex, s1, s2, s3);
    }
    return out;
  }
  float positionSelection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -50.0; //start
    float s2 = 50.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Position Selection";
    if (created == 0) {
      putValueAction(command,
        () -> Select3D.position,
        (v) -> { Select3D.position = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.applyPosValue);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.position, s1, s2, s3, s4);
    }
    return out;
  }
  float rotationSelection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -180.0; //start
    float s2 = 180.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Rotation Selection";
    if (created == 0) {
      putValueAction(command,
        () -> Select3D.rotation,
        (v) -> { Select3D.rotation = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.applyRotValue);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.rotation, s1, s2, s3, s4);
    }
    return out;
  }
  float scaleSelection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -8.0; //start
    float s2 = 8.0; //stop
    float s3 = 1.0; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Scale Selection";
    if (created == 0) {
      putValueAction(command,
        () -> Select3D.scale,
        (v) -> { Select3D.scale = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.applyScaleValue);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.scale, s1, s2, s3, s4);
    }
    return out;
  }
  int pivotAlignmentX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Pivot Alignment X";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.pivotAlignmentX,
        (v) -> { Select3D.pivotAlignmentX = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.selectionChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.pivotAlignmentX, s1, s2, s3);
    }
    return out;
  }
  int pivotAlignmentY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Pivot Alignment Y";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.pivotAlignmentY,
        (v) -> { Select3D.pivotAlignmentY = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.selectionChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.pivotAlignmentY, s1, s2, s3);
    }
    return out;
  }
  int pivotAlignmentZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Pivot Alignment Z";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Select3D.pivotAlignmentZ,
        (v) -> { Select3D.pivotAlignmentZ = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.selectionChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.pivotAlignmentZ, s1, s2, s3);
    }
    return out;
  }
  float creatorUniformSuperellipsoidPower (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Uniform Superellipsoid Power";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorUniformSuperellipsoidPower,
        (v) -> { User3D.creatorUniformSuperellipsoidPower = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3,
        react.applyCreatePowAll);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorUniformSuperellipsoidPower, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSuperellipsoidPowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Superellipsoid Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSuperellipsoidPowerX,
        (v) -> { User3D.creatorSuperellipsoidPowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSuperellipsoidPowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSuperellipsoidPowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Superellipsoid Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSuperellipsoidPowerY,
        (v) -> { User3D.creatorSuperellipsoidPowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSuperellipsoidPowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSuperellipsoidPowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Superellipsoid Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSuperellipsoidPowerZ,
        (v) -> { User3D.creatorSuperellipsoidPowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSuperellipsoidPowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  // The 15 functions below are the per-shape counterparts of
  // creatorSuperellipsoidPowerX/Y/Z above: each one exposes one of
  // Box/Octahedron/Sphere/Cylinder/Cushion's own persistent power fields
  // (user3D.pde) as an editable spinner/script-command, instead of the
  // single shared creatorSuperellipsoidPowerX/Y/Z triple those 5 shapes
  // used to stamp a literal into on every click.
  float creatorBoxPowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Box Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorBoxPowerX,
        (v) -> { User3D.creatorBoxPowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorBoxPowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorBoxPowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Box Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorBoxPowerY,
        (v) -> { User3D.creatorBoxPowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorBoxPowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorBoxPowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Box Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorBoxPowerZ,
        (v) -> { User3D.creatorBoxPowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorBoxPowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorOctahedronPowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Octahedron Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorOctahedronPowerX,
        (v) -> { User3D.creatorOctahedronPowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorOctahedronPowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorOctahedronPowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Octahedron Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorOctahedronPowerY,
        (v) -> { User3D.creatorOctahedronPowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorOctahedronPowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorOctahedronPowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Octahedron Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorOctahedronPowerZ,
        (v) -> { User3D.creatorOctahedronPowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorOctahedronPowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSpherePowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Sphere Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSpherePowerX,
        (v) -> { User3D.creatorSpherePowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSpherePowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSpherePowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Sphere Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSpherePowerY,
        (v) -> { User3D.creatorSpherePowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSpherePowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorSpherePowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Sphere Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorSpherePowerZ,
        (v) -> { User3D.creatorSpherePowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorSpherePowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCylinderPowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cylinder Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCylinderPowerX,
        (v) -> { User3D.creatorCylinderPowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCylinderPowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCylinderPowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cylinder Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCylinderPowerY,
        (v) -> { User3D.creatorCylinderPowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCylinderPowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCylinderPowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cylinder Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCylinderPowerZ,
        (v) -> { User3D.creatorCylinderPowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCylinderPowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCushionPowerX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cushion Power X";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCushionPowerX,
        (v) -> { User3D.creatorCushionPowerX = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCushionPowerX, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCushionPowerY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cushion Power Y";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCushionPowerY,
        (v) -> { User3D.creatorCushionPowerY = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCushionPowerY, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  float creatorCushionPowerZ (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float out = 0;
    String command = "Creator Cushion Power Z";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorCushionPowerZ,
        (v) -> { User3D.creatorCushionPowerZ = v; },
        () -> (float) (0.5), () -> (float) (CubePower), 0.001,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorCushionPowerZ, 0.5, CubePower, -2, 0.001);
    }
    return out;
  }
  int creatorModel1DTypeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 0; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Model1D Type Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorModel1DTypeIndex,
        (v) -> { User3D.creatorModel1DTypeIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DTypeIndex, s1, s2, s3);
    }
    return out;
  }
  int creatorModel1DDegreeMax (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 12; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Model1D Degree Max";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorModel1DDegreeMax,
        (v) -> { User3D.creatorModel1DDegreeMax = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DDegreeMax, s1, s2, s3);
    }
    return out;
  }
  int creatorModel1DSeed (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -1; //start
    int s2 = 32767; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Creator Model1D Seed";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.creatorModel1DSeed,
        (v) -> { User3D.creatorModel1DSeed = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DSeed, s1, s2, s3);
    }
    return out;
  }
  float creatorModel1DTrunkSize (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 10; //stop
    float s3 = 0.1; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.1; //round

    float out = 0;
    String command = "Creator Model1D Trunk Size";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DTrunkSize,
        (v) -> { User3D.creatorModel1DTrunkSize = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DTrunkSize, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorModel1DLeafSize (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 1; //stop
    float s3 = 0.01; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.1; //round

    float out = 0;
    String command = "Creator Model1D Leaf Size";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DLeafSize,
        (v) -> { User3D.creatorModel1DLeafSize = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DLeafSize, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorModel1DBranchTilt (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 360; //stop
    float s3 = 5; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.1; //round

    float out = 0;
    String command = "Creator Model1D Branch Tilt";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DBranchTilt,
        (v) -> { User3D.creatorModel1DBranchTilt = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DBranchTilt, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorModel1DBranchTwist (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 360; //stop
    float s3 = 5; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.1; //round

    float out = 0;
    String command = "Creator Model1D Branch Twist";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DBranchTwist,
        (v) -> { User3D.creatorModel1DBranchTwist = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DBranchTwist, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorModel1DBranchRatio (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.05; //start
    float s2 = 1; //stop
    float s3 = 0.05; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.01; //round

    float out = 0;
    String command = "Creator Model1D Branch Ratio";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DBranchRatio,
        (v) -> { User3D.creatorModel1DBranchRatio = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DBranchRatio, s1, s2, s3, s4);
    }
    return out;
  }
  float creatorModel1DTreeBase (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 4; //stop
    float s3 = 0.1; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.01; //round

    float out = 0;
    String command = "Creator Model1D Tree Base";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.creatorModel1DTreeBase,
        (v) -> { User3D.creatorModel1DTreeBase = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.creatorModel1DTreeBase, s1, s2, s3, s4);
    }
    return out;
  }
  boolean TerrainLoadTextures (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Load Textures";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.loadTexture ? 1f : 0f),
        (v) -> { Terrain.loadTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.applyLandLoadTextures);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.loadTexture);
    }
    return out;
  }
  boolean TerrainLoadMesh (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Load Mesh";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.loadMesh ? 1f : 0f),
        (v) -> { Terrain.loadMesh = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.applyLandLoadMesh);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.loadMesh);
    }
    return out;
  }
  int TerrainSkipStart (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Terrain Skip Start";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Terrain.skipStart,
        (v) -> { Terrain.skipStart = int(v); },
        () -> (float) (0), () -> (float) (Terrain.rowCount - 1), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.skipStart, 0, Terrain.rowCount - 1, 1);
    }
    return out;
  }
  int TerrainSkipEnd (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Terrain Skip End";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Terrain.skipEnd,
        (v) -> { Terrain.skipEnd = int(v); },
        () -> (float) (0), () -> (float) (Terrain.rowCount - 1), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.skipEnd, 0, Terrain.rowCount - 1, 1);
    }
    return out;
  }
  boolean TerrainDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.displaySurface ? 1f : 0f),
        (v) -> { Terrain.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.displaySurface);
    }
    return out;
  }
  boolean TerrainDisplayTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Display Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.displayTexture ? 1f : 0f),
        (v) -> { Terrain.displayTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.displayTexture);
    }
    return out;
  }
  boolean TerrainDisplayPoints (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Display Points";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.displayPoints ? 1f : 0f),
        (v) -> { Terrain.displayPoints = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.displayPoints);
    }
    return out;
  }
  boolean TerrainDisplayDepth (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Display Depth";
    if (created == 0) {
      putValueAction(command,
        () -> (Terrain.displayDepth ? 1f : 0f),
        (v) -> { Terrain.displayDepth = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.displayDepth);
    }
    return out;
  }
  boolean Model2DsDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Model2Ds Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allModel2Ds.displayAll ? 1f : 0f),
        (v) -> { allModel2Ds.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allModel2Ds.displayAll);
    }
    return out;
  }
  boolean Model1DsDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Model1Ds Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allModel1Ds.displayAll ? 1f : 0f),
        (v) -> { allModel1Ds.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allModel1Ds.displayAll);
    }
    return out;
  }
  boolean Model1DsDisplayLeaves (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Model1Ds Display Leaves";
    if (created == 0) {
      putValueAction(command,
        () -> (allModel1Ds.displayLeaves ? 1f : 0f),
        (v) -> { allModel1Ds.displayLeaves = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allModel1Ds.displayLeaves);
    }
    return out;
  }
  boolean PolylinesDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Polylines Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allPolylines.displayAll ? 1f : 0f),
        (v) -> { allPolylines.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allPolylines.displayAll);
    }
    return out;
  }
  boolean FacesDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Faces Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allFaces.displayAll ? 1f : 0f),
        (v) -> { allFaces.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.displayAll);
    }
    return out;
  }
  boolean SolidsDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Solids Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolids.displayAll ? 1f : 0f),
        (v) -> { allSolids.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolids.displayAll);
    }
    return out;
  }
  boolean SectionsDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sections Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allSections.displayAll ? 1f : 0f),
        (v) -> { allSections.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSections.displayAll);
    }
    return out;
  }
  boolean WindRoseDisplayImage (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "WindRoses displayImage";
    if (created == 0) {
      putValueAction(command,
        () -> (allWindRoses.displayImage ? 1f : 0f),
        (v) -> { allWindRoses.displayImage = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindRoses.displayImage);
    }
    return out;
  }
  float WindRosePlaneSize (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 50; //start
    float s2 = 3200; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Wind Roses Plane Size";
    if (created == 0) {
      putValueAction(command,
        () -> allWindRoses.planeSize,
        (v) -> { allWindRoses.planeSize = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindRoses.planeSize, s1, s2, s3, s4);
    }
    return out;
  }
  boolean Sky3DDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sky3D Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Sky3D.displaySurface ? 1f : 0f),
        (v) -> { Sky3D.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.displaySurface);
    }
    return out;
  }
  boolean Sky3DDisplayStarsTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sky3D Display Stars Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Sky3D.displayStarsTexture ? 1f : 0f),
        (v) -> { Sky3D.displayStarsTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.displayStarsTexture);
    }
    return out;
  }
  boolean Sun3DDisplayPath (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sun3D Display Path";
    if (created == 0) {
      putValueAction(command,
        () -> (Sun3D.displayPath ? 1f : 0f),
        (v) -> { Sun3D.displayPath = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.displayPath);
    }
    return out;
  }
  boolean Sun3DDisplayPattern (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sun3D Display Pattern";
    if (created == 0) {
      putValueAction(command,
        () -> (Sun3D.displayPattern ? 1f : 0f),
        (v) -> { Sun3D.displayPattern = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.displayPattern);
    }
    return out;
  }
  int currentCameraIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Current Camera Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) WIN3D.currentCameraIndex,
        (v) -> { WIN3D.currentCameraIndex = int(v); },
        // allCameras.num - 1, not allCameras.num: a count, not the last
        // valid index - the same off-by-one "Next"/"Previous Camera" in
        // actions.pde both guard against. Left at .num, this command
        // would validate an out-of-range index as in-bounds and crash
        // WIN3D.apply_currentCameraIndex()'s array access downstream.
        () -> (float) (0), () -> (float) max(0, allCameras.num - 1), 1,
        u1, u2, u3,
        react.applyCurrentCamera);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WIN3D.currentCameraIndex, 0, max(0, allCameras.num - 1), 1);
    }
    return out;
  }
  // Script-only by-index reselect for the Schedule tab's own Activity/WBS
  // explorer selection - see scheduleSelectActivityByIndex()/
  // scheduleSelectWbsNodeByIndex() (scheduleMenuActions.pde) for the
  // actual validation (including the isDeleted() tombstone check this
  // command's own min/max range clamp can't express) and field-setting.
  // created==0 only: deliberately never wires a UI_rollout.Spinner(...)
  // call into any draw() site, unlike currentCameraIndex just below -
  // the Schedule tab's own explorer is click-based, not spinner-based,
  // so there is no widget for this command to draw as; it only ever
  // exists as a script/command-line action.
  int selectActivityIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    if (created == 0) {
      putValueAction("Select Activity",
        // putValueAction only calls the setter when getter.get() !=
        // the requested value, so the getter has to fold
        // currentScheduleSelectionKind in too - otherwise re-running
        // "Select Activity N" to switch back from a currently-selected
        // WBS node (same N as before, different kind) would look like
        // a no-op and skip the setter entirely, leaving
        // currentScheduleSelectionKind stuck on "wbs".
        () -> (float) (UI_rollout.currentScheduleSelectionKind.equals("activity") ? UI_rollout.currentActivityIndex : -1),
        (v) -> { scheduleSelectActivityByIndex(int(v)); },
        () -> (float) (0), () -> (float) max(0, allActivities.num - 1), 1,
        u1, u2, u3,
        react.viewChangedOnly);
    }
    return 0;
  }
  int selectWbsNodeIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    if (created == 0) {
      putValueAction("Select WBS",
        // Same reasoning as selectActivityIndex() just above: fold
        // currentScheduleSelectionKind into the getter so switching
        // from a currently-selected Activity back to the same-numbered
        // WBS node isn't mistaken for a no-op.
        () -> (float) (UI_rollout.currentScheduleSelectionKind.equals("wbs") ? UI_rollout.currentWbsNodeIndex : -1),
        (v) -> { scheduleSelectWbsNodeByIndex(int(v)); },
        () -> (float) (0), () -> (float) max(0, allWbsNodes.num - 1), 1,
        u1, u2, u3,
        react.viewChangedOnly);
    }
    return 0;
  }
  float cameraClipNear (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.01; //start
    float s2 = 100; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Camera Clip Near";
    if (created == 0) {
      putValueAction(command,
        () -> WIN3D.cameraClipNear,
        (v) -> { WIN3D.cameraClipNear = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WIN3D.cameraClipNear, s1, s2, s3, s4);
    }
    return out;
  }
  float cameraClipFar (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1000; //start
    float s2 = 2000000000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Camera Clip Far";
    if (created == 0) {
      putValueAction(command,
        () -> WIN3D.cameraClipFar,
        (v) -> { WIN3D.cameraClipFar = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, WIN3D.cameraClipFar, s1, s2, s3, s4);
    }
    return out;
  }
  boolean Create3DDisplayVertices (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Create3D Display Vertices";
    if (created == 0) {
      putValueAction(command,
        () -> (allPoints.displayAll ? 1f : 0f),
        (v) -> { allPoints.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allPoints.displayAll);
    }
    return out;
  }
  boolean Create3DDisplayEdges (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Create3D Display Edges";
    if (created == 0) {
      putValueAction(command,
        () -> (allFaces.displayEdges ? 1f : 0f),
        (v) -> { allFaces.displayEdges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.displayEdges);
    }
    return out;
  }
  boolean Create3DDisplayNormals (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Create3D Display Normals";
    if (created == 0) {
      putValueAction(command,
        () -> (allFaces.showNormalLines ? 1f : 0f),
        (v) -> { allFaces.showNormalLines = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.showNormalLines);
    }
    return out;
  }
  boolean CamerasDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Cameras Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allCameras.displayAll ? 1f : 0f),
        (v) -> { allCameras.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allCameras.displayAll);
    }
    return out;
  }
  int impactDisplayDay (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Impact Display Day";
    if (created == 0) {
      putValueAction(command,
        () -> (float) impactDisplayDay,
        (v) -> { impactDisplayDay = int(v); },
        () -> (float) (0), () -> (float) (STUDY.endDay - STUDY.startDay), 1,
        u1, u2, u3,
        react.caseBarOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, impactDisplayDay, 0, STUDY.endDay - STUDY.startDay, 1);
    }
    return out;
  }
  boolean SolarImpactsDisplayImage (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "SolarImpacts displayImage";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolarImpacts.displayImage ? 1f : 0f),
        (v) -> { allSolarImpacts.displayImage = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolarImpacts.displayImage);
    }
    return out;
  }
  boolean SolidImpactsDisplayImage (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "SolidImpacts displayImage";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolidImpacts.displayImage ? 1f : 0f),
        (v) -> { allSolidImpacts.displayImage = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.displayImage);
    }
    return out;
  }
  int SolarImpacts_sectionType (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop - 0:off, 1:on
    int s3 = 1; //step

    int out = 0;
    String command = "SolarImpacts sectionType";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allSolarImpacts.sectionType,
        (v) -> { allSolarImpacts.sectionType = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolarImpacts.sectionType, s1, s2, s3);
    }
    return out;
  }
  int SolidImpacts_sectionType (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop - 0:off, 1:on
    int s3 = 1; //step

    int out = 0;
    String command = "SolidImpacts sectionType";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allSolidImpacts.sectionType,
        (v) -> { allSolidImpacts.sectionType = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.sectionType, s1, s2, s3);
    }
    return out;
  }
  float SolidImpacts_grade (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0001; //start
    float s2 = 64.0; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Grade";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.Grade,
        (v) -> { allSolidImpacts.Grade = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.Grade, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_power (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0001; //start
    float s2 = 64.0; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Power";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.Power,
        (v) -> { allSolidImpacts.Power = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.Power, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_rotX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -360; //start
    float s2 = 360; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts RotX";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.rotX,
        (v) -> { allSolidImpacts.rotX = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts rotX", allSolidImpacts.rotX, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_z (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -1000; //start
    float s2 = 1000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Z";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.Z,
        (v) -> { allSolidImpacts.Z = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts z", allSolidImpacts.Z, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_positionStep (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 5; //start
    float s2 = 80; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Position Step";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.positionStep,
        (v) -> { allSolidImpacts.positionStep = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.positionStep, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_sizeX (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 3200; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts SizeX";
    if (created == 0) {
      // SizeX is now derived from the section's own 4 corners (no
      // longer an independently stored field - see f_data's own
      // comment, sections.pde), so this spinner's own setter scales
      // every corner's X proportionally to hit the requested width,
      // the same as scale3D.pde's own Sections() handling.
      putValueAction(command,
        () -> allSolidImpacts.getSizeX(),
        (v) -> { allSolidImpacts.setSizeX(v); },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts sizeX", allSolidImpacts.getSizeX(), s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_sizeY (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 3200; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts SizeY";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.getSizeY(),
        (v) -> { allSolidImpacts.setSizeY(v); },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts sizeY", allSolidImpacts.getSizeY(), s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_x (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -10000; //start
    float s2 = 10000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts X";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.X,
        (v) -> { allSolidImpacts.X = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts x", allSolidImpacts.X, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_y (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = -10000; //start
    float s2 = 10000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Y";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.Y,
        (v) -> { allSolidImpacts.Y = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "SolidImpacts y", allSolidImpacts.Y, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_windSpeed (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1; //start
    float s2 = 16; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solid Impacts Wind Speed";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.WindSpeed,
        (v) -> { allSolidImpacts.WindSpeed = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.WindSpeed, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidImpacts_windDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 360; //stop
    float s3 = 15; //step

    float out = 0;
    String command = "Solid Impacts Wind Direction";
    if (created == 0) {
      putValueAction(command,
        () -> allSolidImpacts.WindDirection,
        (v) -> { allSolidImpacts.WindDirection = v; },
        s1, s2, s3,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.WindDirection, s1, s2, s3);
    }
    return out;
  }
  int SolidImpacts_processSubDivisions (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 3; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Solid Impacts Process Sub Divisions";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allSolidImpacts.Process_subDivisions,
        (v) -> { allSolidImpacts.Process_subDivisions = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.Process_subDivisions, s1, s2, s3);
    }
    return out;
  }
  boolean SolidImpactsDisplayPoints (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "SolidImpacts displayPoints";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolidImpacts.displayPoints ? 1f : 0f),
        (v) -> { allSolidImpacts.displayPoints = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.displayPoints);
    }
    return out;
  }
  boolean SolidImpactsDisplayLines (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Solid Impacts Display Lines";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolidImpacts.displayLines ? 1f : 0f),
        (v) -> { allSolidImpacts.displayLines = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.displayLines);
    }
    return out;
  }
  boolean WindFlowsDisplayAll (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "WindFlows Display All";
    if (created == 0) {
      putValueAction(command,
        () -> (allWindFlows.displayAll ? 1f : 0f),
        (v) -> { allWindFlows.displayAll = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindFlows.displayAll);
    }
    return out;
  }
  int Create3DDisplayTessellation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 4; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Create3D Display Tessellation";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.displayTessellation,
        (v) -> { allFaces.displayTessellation = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.displayTessellation, s1, s2, s3);
    }
    return out;
  }
  int TerrainDisplayTessellation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 4; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Terrain displayTessellation";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Terrain.displayTessellation,
        (v) -> { Terrain.displayTessellation = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.displayTessellation, s1, s2, s3);
    }
    return out;
  }
  int Sky3DDisplayTessellation (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 4; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Sky3D displayTessellation";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sky3D.displayTessellation,
        (v) -> { Sky3D.displayTessellation = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.displayTessellation, s1, s2, s3);
    }
    return out;
  }
  float Sky3DRadius (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1; //start
    float s2 = 4000000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Sky3D Radius";
    if (created == 0) {
      putValueAction(command,
        () -> Sky3D.radius,
        (v) -> { Sky3D.radius = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.radius, s1, s2, s3, s4);
    }
    return out;
  }
  boolean Tropo3DDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Tropo3D Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Tropo3D.displaySurface ? 1f : 0f),
        (v) -> { Tropo3D.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Tropo3D.displaySurface);
    }
    return out;
  }
  boolean Tropo3DDisplayTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Tropo3D Display Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Tropo3D.displayTexture ? 1f : 0f),
        (v) -> { Tropo3D.displayTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Tropo3D.displayTexture);
    }
    return out;
  }
  boolean Earth3DDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Earth3D Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Earth3D.displaySurface ? 1f : 0f),
        (v) -> { Earth3D.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Earth3D.displaySurface);
    }
    return out;
  }
  boolean Earth3DDisplayTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Earth3D Display Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Earth3D.displayTexture ? 1f : 0f),
        (v) -> { Earth3D.displayTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Earth3D.displayTexture);
    }
    return out;
  }
  float Earth3DLevelOfDetail (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1.0 / 16.0; //start
    float s2 = 16.0; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Earth3D Level Of Detail";
    if (created == 0) {
      putValueAction(command,
        () -> Earth3D.levelOfDetail,
        (v) -> { Earth3D.levelOfDetail = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Earth3D.levelOfDetail, s1, s2, s3, s4);
    }
    return out;
  }
  boolean Moon3DDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Moon3D Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Moon3D.displaySurface ? 1f : 0f),
        (v) -> { Moon3D.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Moon3D.displaySurface);
    }
    return out;
  }
  boolean Moon3DDisplayTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Moon3D Display Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Moon3D.displayTexture ? 1f : 0f),
        (v) -> { Moon3D.displayTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Moon3D.displayTexture);
    }
    return out;
  }
  boolean Moon3DFitInSkyDome (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Moon3D Fit In Sky Dome";
    if (created == 0) {
      putValueAction(command,
        () -> (Moon3D.fitInSkyDome ? 1f : 0f),
        (v) -> { Moon3D.fitInSkyDome = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Moon3D.fitInSkyDome);
    }
    return out;
  }
  boolean AllPlanets3DDisplay (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "AllPlanets3D Display";
    if (created == 0) {
      putValueAction(command,
        () -> (AllPlanets3D.display ? 1f : 0f),
        (v) -> { AllPlanets3D.display = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, AllPlanets3D.display);
    }
    return out;
  }
  boolean Sun3DDisplaySurface (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sun3D Display Surface";
    if (created == 0) {
      putValueAction(command,
        () -> (Sun3D.displaySurface ? 1f : 0f),
        (v) -> { Sun3D.displaySurface = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.displaySurface);
    }
    return out;
  }
  boolean Sun3DDisplayTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sun3D Display Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (Sun3D.displayTexture ? 1f : 0f),
        (v) -> { Sun3D.displayTexture = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.displayTexture);
    }
    return out;
  }
  boolean Sun3DFitInSkyDome (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Sun3D Fit In Sky Dome";
    if (created == 0) {
      putValueAction(command,
        () -> (Sun3D.fitInSkyDome ? 1f : 0f),
        (v) -> { Sun3D.fitInSkyDome = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.fitInSkyDome);
    }
    return out;
  }
  float celestialMagnification (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1; //start
    float s2 = 64; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)

    float out = 0;
    String command = "Celestial Magnification";
    if (created == 0) {
      putValueAction(command,
        () -> celestialMagnification,
        (v) -> { celestialMagnification = v; },
        s1, s2, Math.abs(s3),
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, celestialMagnification, s1, s2, s3);
    }
    return out;
  }
  float overallScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0000001; //start
    float s2 = 1000000; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.000001; //round

    float out = 0;
    String command = "World Scale";
    if (created == 0) {
      putValueAction(command,
        () -> overallScale,
        (v) -> { overallScale = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, overallScale, s1, s2, s3, s4);
    }
    return out;
  }
  float faceToSectionLift (int created) {
    // No viewport/study/world redraw depends on this one - it's only
    // ever read at the moment "Face >> Section" (faceToSection.pde)
    // actually runs, not on every frame the way overallScale/
    // celestialMagnification's own WIN3D-affecting values are.
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 10; //stop
    float s3 = 0.01; //step (positive = plain add/subtract on +/- click, unlike overallScale's geometric one - a lift distance has no natural "double it" meaning)

    float out = 0;
    String command = "Face To Section Lift";
    if (created == 0) {
      putValueAction(command,
        () -> FACE_TO_SECTION_LIFT,
        (v) -> { FACE_TO_SECTION_LIFT = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, FACE_TO_SECTION_LIFT, s1, s2, s3);
    }
    return out;
  }
  int plotLayoutIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 8; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Plot Layout Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.plotLayoutIndex,
        (v) -> { STUDY.plotLayoutIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.impactsUpdateFlag);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.plotLayoutIndex, s1, s2, s3);
    }
    return out;
  }
  float verticalUnitScale (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0001; //start
    float s2 = 10000; //stop
    float s3 = -pow(2.0, (1.0 / 2.0)); //step (negative = geometric multiply/divide on +/- click)

    float out = 0;
    String command = "Vertical Unit Scale";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.verticalUnitScale,
        (v) -> { STUDY.verticalUnitScale = v; },
        s1, s2, Math.abs(s3),
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, "Scale (" + allLayers[currentLayerId].descriptions[Language_EN] + ")", STUDY.verticalUnitScale, s1, s2, s3);
    }
    return out;
  }
  boolean showRawLines (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Show Raw Lines";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.showRawLines ? 1f : 0f),
        (v) -> { STUDY.showRawLines = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.showRawLines);
    }
    return out;
  }
  boolean showStatisticalRanges (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Show Statistical Ranges";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.showStatisticalRanges ? 1f : 0f),
        (v) -> { STUDY.showStatisticalRanges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.showStatisticalRanges);
    }
    return out;
  }
  boolean showStatistics (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Show Statistics";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.showNormalLines ? 1f : 0f),
        (v) -> { STUDY.showNormalLines = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.showNormalLines);
    }
    return out;
  }
  boolean showProbabilities (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Show Probabilities";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.showProbabilities ? 1f : 0f),
        (v) -> { STUDY.showProbabilities = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.showProbabilities);
    }
    return out;
  }
  // Bounded to 1-4 on purpose (see STUDY.sonificationHourInterval's own
  // comment, viewport2D.pde) rather than Probability Width Interval's
  // wider 1-24 below - every value in 1-4 divides 24 evenly, and a
  // coarser interval than 4 would start leaving entire hours'-worth of
  // melody out between sparse, hard-to-follow columns.
  int sonificationHourInterval (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 4; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Sonification Hour Interval";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.sonificationHourInterval,
        (v) -> { STUDY.sonificationHourInterval = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.sonificationHourInterval, s1, s2, s3);
    }
    return out;
  }
  int probabilityWidthInterval (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 1; //start
    int s2 = 24; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Probability Width Interval";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.probabilityWidthInterval,
        (v) -> { STUDY.probabilityWidthInterval = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilityWidthInterval, s1, s2, s3);
    }
    return out;
  }
  float probabilityHeightInterval (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 2; //start
    float s2 = 32; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 1; //round

    float out = 0;
    String command = "Probability Height Interval";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.probabilityHeightInterval,
        (v) -> { STUDY.probabilityHeightInterval = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilityHeightInterval, s1, s2, s3, s4);
    }
    return out;
  }
  int Study_activeColorScaleIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Study Active ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.activeColorScaleIndex,
        (v) -> { STUDY.activeColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.activeColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Study_activeColorScaleDirection (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Study Active ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.activeColorScaleDirection,
        (v) -> { STUDY.activeColorScaleDirection = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.activeColorScaleDirection, s1, s2, s3);
    }
    return out;
  }
  float Study_activeColorScaleFactor (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Study Active ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.activeColorScaleFactor,
        (v) -> { STUDY.activeColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.activeColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Study_passiveColorScaleIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Study Passive ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.passiveColorScaleIndex,
        (v) -> { STUDY.passiveColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.passiveColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Study_passiveColorScaleDirection (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Study Passive ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.passiveColorScaleDirection,
        (v) -> { STUDY.passiveColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.passiveColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Study_passiveColorScaleFactor (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Study Passive ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.passiveColorScaleFactor,
        (v) -> { STUDY.passiveColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.passiveColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int statisticalRangesColorScaleIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Statistical Ranges ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.statisticalRangesColorScaleIndex,
        (v) -> { STUDY.statisticalRangesColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.statisticalRangesColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int statisticalRangesColorScaleDirection (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Statistical Ranges ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.statisticalRangesColorScaleDirection,
        (v) -> { STUDY.statisticalRangesColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.statisticalRangesColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float statisticalRangesColorScaleFactor (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Statistical Ranges ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.statisticalRangesColorScaleFactor,
        (v) -> { STUDY.statisticalRangesColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.statisticalRangesColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int probabilitiesColorScaleIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Probabilities ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.probabilitiesColorScaleIndex,
        (v) -> { STUDY.probabilitiesColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilitiesColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int probabilitiesColorScaleDirection (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Probabilities ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.probabilitiesColorScaleDirection,
        (v) -> { STUDY.probabilitiesColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilitiesColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float probabilitiesColorScaleFactor (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Probabilities ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.probabilitiesColorScaleFactor,
        (v) -> { STUDY.probabilitiesColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilitiesColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  float opacityPercentage (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 1; //start
    float s2 = 100; //stop
    float s3 = -pow(2.0, (1.0 / 4.0)); //step (negative = geometric multiply/divide on +/- click)

    float out = 0;
    String command = "Opacity Percentage";
    if (created == 0) {
      putValueAction(command,
        () -> STUDY.opacityPercentage,
        (v) -> { STUDY.opacityPercentage = v; },
        s1, s2, Math.abs(s3),
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.opacityPercentage, s1, s2, s3);
    }
    return out;
  }
  int Faces_activeColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Faces Active ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.activeColorScaleIndex,
        (v) -> { allFaces.activeColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.activeColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Faces_activeColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Faces Active ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.activeColorScaleDirection,
        (v) -> { allFaces.activeColorScaleDirection = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.activeColorScaleDirection, s1, s2, s3);
    }
    return out;
  }
  float Faces_activeColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Faces Active ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allFaces.activeColorScaleFactor,
        (v) -> { allFaces.activeColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.activeColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Faces_passiveColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Faces Passive ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.passiveColorScaleIndex,
        (v) -> { allFaces.passiveColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.passiveColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Faces_passiveColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Faces Passive ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.passiveColorScaleDirection,
        (v) -> { allFaces.passiveColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.passiveColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Faces_passiveColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Faces Passive ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allFaces.passiveColorScaleFactor,
        (v) -> { allFaces.passiveColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.passiveColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Sky3D_activeColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sky3D Active ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sky3D.activeColorScaleIndex,
        (v) -> { Sky3D.activeColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.activeColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Sky3D_activeColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Sky3D Active ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sky3D.activeColorScaleDirection,
        (v) -> { Sky3D.activeColorScaleDirection = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.activeColorScaleDirection, s1, s2, s3);
    }
    return out;
  }
  float Sky3D_activeColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Sky3D Active ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> Sky3D.activeColorScaleFactor,
        (v) -> { Sky3D.activeColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.activeColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Sky3D_passiveColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sky3D Passive ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sky3D.passiveColorScaleIndex,
        (v) -> { Sky3D.passiveColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.passiveColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Sky3D_passiveColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Sky3D Passive ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sky3D.passiveColorScaleDirection,
        (v) -> { Sky3D.passiveColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.passiveColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Sky3D_passiveColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Sky3D Passive ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> Sky3D.passiveColorScaleFactor,
        (v) -> { Sky3D.passiveColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sky3D.passiveColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Sun3D_activeColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sun3D Active ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sun3D.activeColorScaleIndex,
        (v) -> { Sun3D.activeColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.activeColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Sun3D_activeColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Sun3D Active ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sun3D.activeColorScaleDirection,
        (v) -> { Sun3D.activeColorScaleDirection = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.activeColorScaleDirection, s1, s2, s3);
    }
    return out;
  }
  float Sun3D_activeColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Sun3D Active ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> Sun3D.activeColorScaleFactor,
        (v) -> { Sun3D.activeColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.activeColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Sun3D_passiveColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Sun3D Passive ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sun3D.passiveColorScaleIndex,
        (v) -> { Sun3D.passiveColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.passiveColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Sun3D_passiveColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Sun3D Passive ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Sun3D.passiveColorScaleDirection,
        (v) -> { Sun3D.passiveColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.passiveColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Sun3D_passiveColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.125; //start
    float s2 = 8; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Sun3D Passive ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> Sun3D.passiveColorScaleFactor,
        (v) -> { Sun3D.passiveColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Sun3D.passiveColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int SolidsColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Solids ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allSolids.colorScaleIndex,
        (v) -> { allSolids.colorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolids.colorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int SolidsColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Solids ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allSolids.colorScaleDirection,
        (v) -> { allSolids.colorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolids.colorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float SolidsColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0001; //start
    float s2 = 64; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Solids ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allSolids.colorScaleFactor,
        (v) -> { allSolids.colorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3,
        react.recalcImpact);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolids.colorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int TerrainColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Terrain ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Terrain.colorScaleIndex,
        (v) -> { Terrain.colorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.colorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int TerrainColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Terrain ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) Terrain.colorScaleDirection,
        (v) -> { Terrain.colorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.colorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float TerrainColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.001; //start
    float s2 = 0.5; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "Terrain ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> Terrain.colorScaleFactor,
        (v) -> { Terrain.colorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Terrain.colorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Faces_areaColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Faces Area ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.areaColorScaleIndex,
        (v) -> { allFaces.areaColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.areaColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Faces_areaColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Faces Area ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.areaColorScaleDirection,
        (v) -> { allFaces.areaColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.areaColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Faces_areaColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.0001; //start
    float s2 = 64; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.0001; //round

    float out = 0;
    String command = "Faces Area ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allFaces.areaColorScaleFactor,
        (v) -> { allFaces.areaColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.areaColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int Faces_phaseRatioColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Faces Phase Ratio ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.phaseRatioColorScaleIndex,
        (v) -> { allFaces.phaseRatioColorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.phaseRatioColorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int Faces_phaseRatioColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Faces Phase Ratio ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allFaces.phaseRatioColorScaleDirection,
        (v) -> { allFaces.phaseRatioColorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.phaseRatioColorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float Faces_phaseRatioColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.01; //start
    float s2 = 16; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.01; //round

    float out = 0;
    String command = "Faces Phase Ratio ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allFaces.phaseRatioColorScaleFactor,
        (v) -> { allFaces.phaseRatioColorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allFaces.phaseRatioColorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  int WindFlowsColorScaleIndex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "WindFlows ColorScale Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allWindFlows.colorScaleIndex,
        (v) -> { allWindFlows.colorScaleIndex = int(v); },
        () -> (float) (-1), () -> (float) ((colorStyleCount - 1)), 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindFlows.colorScaleIndex, -1, (colorStyleCount - 1), 1);
    }
    return out;
  }
  int WindFlowsColorScaleDirection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = -2; //start
    int s2 = 2; //stop
    int s3 = 2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "WindFlows ColorScale Direction";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allWindFlows.colorScaleDirection,
        (v) -> { allWindFlows.colorScaleDirection = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindFlows.colorScaleDirection, s1, s2, s3, s4);
    }
    return out;
  }
  float WindFlowsColorScaleFactor (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0.01; //start
    float s2 = 1.0; //stop
    float s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 0.001; //round

    float out = 0;
    String command = "WindFlows ColorScale Factor";
    if (created == 0) {
      putValueAction(command,
        () -> allWindFlows.colorScaleFactor,
        (v) -> { allWindFlows.colorScaleFactor = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindFlows.colorScaleFactor, s1, s2, s3, s4);
    }
    return out;
  }
  boolean groupDisplayPivot (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Group Display Pivot";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.groupDisplayPivot ? 1f : 0f),
        (v) -> { Select3D.groupDisplayPivot = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.groupDisplayPivot);
    }
    return out;
  }
  boolean pivotDisplayReference (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Pivot Display Reference";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.pivotDisplayReference ? 1f : 0f),
        (v) -> { Select3D.pivotDisplayReference = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.pivotDisplayReference);
    }
    return out;
  }
  boolean groupDisplayBox (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Group Display Box";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.groupDisplayBox ? 1f : 0f),
        (v) -> { Select3D.groupDisplayBox = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.groupDisplayBox);
    }
    return out;
  }
  boolean groupDisplayEdges (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Group Display Edges";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.groupDisplayEdges ? 1f : 0f),
        (v) -> { Select3D.groupDisplayEdges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.groupDisplayEdges);
    }
    return out;
  }
  boolean faceDisplayEdges (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Face Display Edges";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.faceDisplayEdges ? 1f : 0f),
        (v) -> { Select3D.faceDisplayEdges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.faceDisplayEdges);
    }
    return out;
  }
  boolean faceDisplayVertexSelection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Face Display Vertex Selection";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.faceDisplayVertexSelection ? 1f : 0f),
        (v) -> { Select3D.faceDisplayVertexSelection = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.faceDisplayVertexSelection);
    }
    return out;
  }
  boolean polylineDisplayVertexSelection (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Polyline Display Vertex Selection";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.polylineDisplayVertexSelection ? 1f : 0f),
        (v) -> { Select3D.polylineDisplayVertexSelection = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.polylineDisplayVertexSelection);
    }
    return out;
  }
  boolean vertexDisplayMarkers (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Vertex Display Markers";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.vertexDisplayMarkers ? 1f : 0f),
        (v) -> { Select3D.vertexDisplayMarkers = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.vertexDisplayMarkers);
    }
    return out;
  }
  boolean polylineDisplayVertices (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Polyline Display Vertices";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.polylineDisplayVertices ? 1f : 0f),
        (v) -> { Select3D.polylineDisplayVertices = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.polylineDisplayVertices);
    }
    return out;
  }
  boolean model2DDisplayBounds (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Model2DDisplay Bounds";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.model2DDisplayBounds ? 1f : 0f),
        (v) -> { Select3D.model2DDisplayBounds = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.model2DDisplayBounds);
    }
    return out;
  }
  boolean model1DDisplayBounds (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Model1DDisplay Bounds";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.model1DDisplayBounds ? 1f : 0f),
        (v) -> { Select3D.model1DDisplayBounds = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.model1DDisplayBounds);
    }
    return out;
  }
  boolean solidDisplayEdges (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Solid Display Edges";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.solidDisplayEdges ? 1f : 0f),
        (v) -> { Select3D.solidDisplayEdges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.solidDisplayEdges);
    }
    return out;
  }
  boolean sectionDisplayEdges (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Section Display Edges";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.sectionDisplayEdges ? 1f : 0f),
        (v) -> { Select3D.sectionDisplayEdges = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.sectionDisplayEdges);
    }
    return out;
  }
  boolean cameraDisplayFrustum (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Camera Display Frustum";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.cameraDisplayFrustum ? 1f : 0f),
        (v) -> { Select3D.cameraDisplayFrustum = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.cameraDisplayFrustum);
    }
    return out;
  }
  boolean terrainDisplayVertices (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Terrain Display Vertices";
    if (created == 0) {
      putValueAction(command,
        () -> (Select3D.terrainDisplayVertices ? 1f : 0f),
        (v) -> { Select3D.terrainDisplayVertices = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3,
        react.viewChangedOnly);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, Select3D.terrainDisplayVertices);
    }
    return out;
  }
  float interpolationWeight (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 5; //stop
    float s3 = 0.5; //step

    float out = 0;
    String command = "Interpolation Weight";
    if (created == 0) {
      putValueAction(command,
        () -> interpolationWeight,
        (v) -> { interpolationWeight = v; },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, interpolationWeight, s1, s2, s3);
    }
    return out;
  }
  int climateBasedSolarForecast (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Climate Based Solar Forecast";
    if (created == 0) {
      putValueAction(command,
        () -> (float) climateBasedSolarForecast,
        (v) -> { climateBasedSolarForecast = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, climateBasedSolarForecast, s1, s2, s3);
    }
    return out;
  }
  int climateBasedWeatherForecast (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 2; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Climate Based Weather Forecast";
    if (created == 0) {
      putValueAction(command,
        () -> (float) climateBasedWeatherForecast,
        (v) -> { climateBasedWeatherForecast = int(v); },
        s1, s2, s3,
        u1, u2, u3,
        react.applyTimeChange);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, climateBasedWeatherForecast, s1, s2, s3);
    }
    return out;
  }
  int developLayerOption (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 11; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Develop Layer Option";
    if (created == 0) {
      putValueAction(command,
        () -> (float) developLayerOption,
        (v) -> { developLayerOption = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, developLayerOption, s1, s2, s3);
    }
    return out;
  }
  int developLayerInterval (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 3; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Develop Layer Interval";
    if (created == 0) {
      putValueAction(command,
        () -> (float) developLayerInterval,
        (v) -> { developLayerInterval = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, developLayerInterval, s1, s2, s3);
    }
    return out;
  }
  float developLayerAngleInclination (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 90; //stop
    float s3 = 5; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 1; //round

    float out = 0;
    String command = "Develop Layer Angle Inclination";
    if (created == 0) {
      putValueAction(command,
        () -> developLayerAngleInclination,
        (v) -> { developLayerAngleInclination = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, developLayerAngleInclination, s1, s2, s3, s4);
    }
    return out;
  }
  float developLayerAngleOrientation (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = 0; //start
    float s2 = 360; //stop
    float s3 = 15; //step (negative = geometric multiply/divide on +/- click)
    float s4 = 1; //round

    float out = 0;
    String command = "Develop Layer Angle Orientation";
    if (created == 0) {
      putValueAction(command,
        () -> developLayerAngleOrientation,
        (v) -> { developLayerAngleOrientation = v; },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, developLayerAngleOrientation, s1, s2, s3, s4);
    }
    return out;
  }
  int currentDataSource (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int out = 0;
    String command = "Current Data Source";
    if (created == 0) {
      putValueAction(command,
        () -> (float) currentDataSource,
        (v) -> { currentDataSource = int(v); },
        () -> (float) (0), () -> (float) (MAXIMUM_dataID), 1,
        u1, u2, u3,
        react.impactsUpdateFlag);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, currentDataSource, 0, MAXIMUM_dataID, 1);
    }
    return out;
  }
  int impactLayerIndex (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 8; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Impact Layer Index";
    if (created == 0) {
      putValueAction(command,
        () -> (float) STUDY.impactLayerIndex,
        (v) -> { STUDY.impactLayerIndex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.impactLayerIndex, s1, s2, s3);
    }
    return out;
  }
  boolean rawLinesExporter (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Raw Lines Exporter";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.rawLinesExporter ? 1f : 0f),
        (v) -> { STUDY.rawLinesExporter = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.rawLinesExporter);
    }
    return out;
  }
  boolean normalLinesExporter (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Normal Lines Exporter";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.normalLinesExporter ? 1f : 0f),
        (v) -> { STUDY.normalLinesExporter = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.normalLinesExporter);
    }
    return out;
  }
  boolean probabilitiesExporter (int created) {
    int u1 = 1; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Probabilities Exporter";
    if (created == 0) {
      putValueAction(command,
        () -> (STUDY.probabilitiesExporter ? 1f : 0f),
        (v) -> { STUDY.probabilitiesExporter = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, STUDY.probabilitiesExporter);
    }
    return out;
  }
  float exporterScale (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    float s1 = .001; //start
    float s2 = 1000; //stop
    float s3 = -0.1; //step (negative = geometric multiply/divide on +/- click)

    float out = 0;
    String command = "Exporter Scale";
    if (created == 0) {
      putValueAction(command,
        () -> User3D.exporterScale,
        (v) -> { User3D.exporterScale = v; },
        s1, s2, Math.abs(s3),
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterScale, s1, s2, s3);
    }
    return out;
  }
  int exporterYaxisUp (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Exporter Yaxis Up";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.exporterYaxisUp,
        (v) -> { User3D.exporterYaxisUp = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterYaxisUp, s1, s2, s3);
    }
    return out;
  }
  int exporterPrecisionVertex (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 6; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Exporter Precision Vertex";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.exporterPrecisionVertex,
        (v) -> { User3D.exporterPrecisionVertex = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterPrecisionVertex, s1, s2, s3);
    }
    return out;
  }
  int exporterPrecisionVertexTexture (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 6; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Exporter Precision Vertex Texture";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.exporterPrecisionVertexTexture,
        (v) -> { User3D.exporterPrecisionVertexTexture = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterPrecisionVertexTexture, s1, s2, s3);
    }
    return out;
  }
  int exporterMaintainPolygons (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 0; //start
    int s2 = 1; //stop
    int s3 = 1; //step

    int out = 0;
    String command = "Exporter Maintain Polygons";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.exporterMaintainPolygons,
        (v) -> { User3D.exporterMaintainPolygons = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterMaintainPolygons, s1, s2, s3);
    }
    return out;
  }
  boolean exporterMaterialLibrary (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Exporter Material Library";
    if (created == 0) {
      putValueAction(command,
        () -> (User3D.exporterMaterialLibrary ? 1f : 0f),
        (v) -> { User3D.exporterMaterialLibrary = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterMaterialLibrary);
    }
    return out;
  }
  boolean exporterDoubleSided (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Exporter Double Sided";
    if (created == 0) {
      putValueAction(command,
        () -> (User3D.exporterDoubleSided ? 1f : 0f),
        (v) -> { User3D.exporterDoubleSided = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterDoubleSided);
    }
    return out;
  }
  boolean exporterExtraParams (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Exporter Extra Params";
    if (created == 0) {
      putValueAction(command,
        () -> (User3D.exporterExtraParams ? 1f : 0f),
        (v) -> { User3D.exporterExtraParams = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterExtraParams);
    }
    return out;
  }
  int exporterColorScaleResolution (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 32; //start
    int s2 = 2048; //stop
    int s3 = -2; //step (negative = geometric multiply/divide on +/- click)
    int s4 = 1; //round

    int out = 0;
    String command = "Exporter ColorScale Resolution";
    if (created == 0) {
      putValueAction(command,
        () -> (float) User3D.exporterColorScaleResolution,
        (v) -> { User3D.exporterColorScaleResolution = int(v); },
        s1, s2, s4,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, User3D.exporterColorScaleResolution, s1, s2, s3, s4);
    }
    return out;
  }
  boolean Record_SolidImpact_in_JPG (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Record Solid Impact in JPG";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolidImpacts.record_IMG ? 1f : 0f),
        (v) -> { allSolidImpacts.record_IMG = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.record_IMG);
    }
    return out;
  }
  boolean Record_SolidImpact_in_PDF (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Record Solid Impact In PDF";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolidImpacts.record_PDF ? 1f : 0f),
        (v) -> { allSolidImpacts.record_PDF = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolidImpacts.record_PDF);
    }
    return out;
  }
  boolean Record_Solar_Analysis_in_JPG (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 0; // updateWIN3D
    int u3 = 0; // updateWORLD

    boolean out = false;
    String command = "Record Solar Analysis in JPG";
    if (created == 0) {
      putValueAction(command,
        () -> (allSolarImpacts.record_IMG ? 1f : 0f),
        (v) -> { allSolarImpacts.record_IMG = (v >= 0.5f); },
        0, 1, 1,
        u1, u2, u3);
    } else {
      out = UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allSolarImpacts.record_IMG);
    }
    return out;
  }
  int WindRoseImageResolution (int created) {
    int u1 = 0; // updateSTUDY
    int u2 = 1; // updateWIN3D
    int u3 = 0; // updateWORLD

    int s1 = 200; //start
    int s2 = 600; //stop
    int s3 = 100; //step

    int out = 0;
    String command = "Wind Roses Image Resolution";
    if (created == 0) {
      putValueAction(command,
        () -> (float) allWindRoses.imageResolution,
        (v) -> { allWindRoses.imageResolution = int(v); },
        s1, s2, s3,
        u1, u2, u3);
    } else {
      out = int(UI_rollout.Spinner(X_control, Y_control, u1, u2, u3, command, allWindRoses.imageResolution, s1, s2, s3));
    }
    return out;
  }
}

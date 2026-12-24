// MIDI export for the "music from weather" sonification -
// sonification.pde has the underlying pitch math and design rationale;
// this file wires it to the currently loaded ensemble/climate data and
// writes a Standard MIDI File. One quarter-note's worth of melody per
// column across STUDY.startDay..endDay, for whichever LAYER
// currentLayerId points at - NOT fixed to air temperature, so switching
// the Days:/parameter selector elsewhere in the app changes what gets
// sonified here too, the same way it already changes plotHourly()'s
// own chart (setupPlot_schedule()'s own header comment, viewport2D.pde,
// already relies on this). "Column" covers both cadences this feature
// was designed for without any separate code path: an hourly
// forecast/typical-day window (STUDY.dayIncrement==STUDY.
// daysMergedCount==1, one real day per column) and a climate-archive/
// typical-year window (STUDY.dayIncrement/daysMergedCount left at their
// own defaults - 12 divisions/year, each pooling the +/-15 days merged
// around it) - sonificationGatherNormals() below pools across whatever
// STUDY.daysMergedCount is actually set to either way, rather than
// assuming one or the other.
//
// Uses the JDK's own javax.sound.midi (no external dependency) -
// referenced by fully-qualified name throughout rather than an import
// line, the same convention this codebase already uses for other
// built-in Java classes it reaches for occasionally (e.g.
// java.util.Arrays.fill(), findScenarioCloseToDailyStatistic.pde and
// elsewhere).

// Builds one column's worth of pitches (sonificationLaneOrderForMode()'s
// own lane order for mode, sonification.pde - the 8-step up-from-Min-
// to-Max-and-back-down melody sweep for SONIFICATION_MODE_ABSOLUTE/
// _NORMALIZED/_OVERLAID, the 4-step Min/Max-free sweep for
// SONIFICATION_MODE_OVERLAPPED, the 3 simultaneous "middle" lanes for
// SONIFICATION_MODE_CHORD/_CHORD3, or all 5 simultaneous lanes for
// SONIFICATION_MODE_CHORD5) from this interval's own 9 NORMAL()-computed
// stats (normals, STAT_N_* indexed, normal.pde) and the currently
// selected layer's own chart-axis bounds (layerRangeLow/layerRangeHigh -
// sonificationLayerRange(), sonification.pde). Normalized and Chord use
// Option A's per-lane/per-interval pitch math (Overlapped's own Option-A
// voice is built on it too, differing only in which lanes sound and
// whether they're swept or simultaneous - see sonification.pde's own
// header comment); Absolute, Chord3, and Chord5 all use Option B's
// single shared scale instead (Chord3/Chord5 are exactly Chord's own
// idea of simultaneous lanes, just placed with Option B rather than
// Option A - sonification.pde's own header comment on each explains
// why); Overlaid/Overlapped use BOTH, one note each, for every step
// (sonificationVoicesPerStep() above returns 2 for those two alone) -
// the returned array is laneOrder.length * sonificationVoicesPerStep(mode)
// long, step s's own voices sitting at indices [s*voicesPerStep,
// s*voicesPerStep+voicesPerStep), Option B first then Option A for
// Overlaid/Overlapped specifically, so a caller that only wants one of
// those two modes' own "Absolute voice" can still find it at the same
// relative offset every step. Pure - takes already-computed values, no
// reading of live STUDY/LAYER state itself - same split sonification.pde's
// own functions already use, so this is unit-testable the same way.
int[] sonificationColumnPitches (float[] normals, int mode, int melodyShape, float layerRangeLow, float layerRangeHigh) {
  int[] laneOrder = sonificationLaneOrderForMode(mode, melodyShape);
  int voicesPerStep = sonificationVoicesPerStep(mode);
  int[] pitches = new int[laneOrder.length * voicesPerStep];

  float intervalMin = normals[STAT_N_Min];
  float intervalMax = normals[STAT_N_Max];

  boolean usesSharedScale = (mode == SONIFICATION_MODE_ABSOLUTE || mode == SONIFICATION_MODE_CHORD3 || mode == SONIFICATION_MODE_CHORD5);

  for (int step = 0; step < laneOrder.length; step++) {
    int lane = laneOrder[step];
    float value = normals[SONIFICATION_STAT_ORDER[lane]];
    int base = step * voicesPerStep;

    if (voicesPerStep == 2) {
      pitches[base] = sonifyPitchOptionB(value, layerRangeLow, layerRangeHigh);
      pitches[base + 1] = sonifyPitchOptionA(lane, value, intervalMin, intervalMax);
    } else if (usesSharedScale) {
      pitches[base] = sonifyPitchOptionB(value, layerRangeLow, layerRangeHigh);
    } else {
      pitches[base] = sonifyPitchOptionA(lane, value, intervalMin, intervalMax);
    }
  }

  return pitches;
}

// Old, single-argument signature kept as a plain delegate to the
// 5-argument version above with melodyShape fixed at SONIFICATION_
// MELODY_SHAPE_MIRROR - any existing caller/test built against the
// original signature keeps compiling and keeps seeing exactly the shape
// it always saw, unchanged by this option's addition.
int[] sonificationColumnPitches (float[] normals, int mode, float layerRangeLow, float layerRangeHigh) {
  return sonificationColumnPitches(normals, mode, SONIFICATION_MELODY_SHAPE_MIRROR, layerRangeLow, layerRangeHigh);
}

// The MIDI tick a columnIndex-th column's own melody starts on - one
// quarter note (ticksPerQuarterNote ticks, a Sequence's own PPQ
// resolution) per column, back to back, no gaps. Split out (like
// sonificationMelodyStepTicks() below) purely so the tick arithmetic is
// unit-testable without building an actual javax.sound.midi.Sequence.
int sonificationColumnStartTick (int columnIndex, int ticksPerQuarterNote) {
  return columnIndex * ticksPerQuarterNote;
}

// How many ticks each of a column's own stepCount melody steps occupies,
// at a Sequence's given PPQ resolution - stepCount is the current
// mode's own sonificationLaneOrderForMode(mode).length (8 for Absolute/
// Normalized/Overlaid, SONIFICATION_MELODY_SUBDIVISIONS's own value; 4
// for Overlapped), a parameter rather than always reading that one
// constant so every mode's own steps fill the same one-quarter-note
// column regardless of how many steps it sweeps, not just the 8-step
// modes. ticksPerQuarterNote is expected to divide evenly by whichever
// stepCount is passed (96/8=12, 96/4=24, the resolution
// exportSonificationMidi() below actually uses), so every step gets the
// exact same length with no rounding drift to accumulate across a
// column.
int sonificationMelodyStepTicks (int ticksPerQuarterNote, int stepCount) {
  return ticksPerQuarterNote / stepCount;
}

// This step's own note-on tick within columnStartTick's column -
// Absolute/Normalized stagger each of their 8 steps stepTicks apart in
// turn (the melody sweep); a chord-like mode (Chord/Chord3/Chord5 -
// sonificationModeIsChordLike(), sonification.pde) has no subdivisions of
// its own (sonification.pde's own header comment on each) - every one of
// its notes starts together, right at the column's own start, regardless
// of step. Split out (like sonificationColumnStartTick()/
// sonificationMelodyStepTicks() above) purely so the tick arithmetic is
// unit-testable without building an actual javax.sound.midi.Sequence.
int sonificationNoteOnTick (int mode, int step, int columnStartTick, int stepTicks) {
  return sonificationModeIsChordLike(mode) ? columnStartTick : columnStartTick + (step * stepTicks);
}

// This note's own note-off tick, given its own onTick - Absolute/
// Normalized each note lasts exactly one step (stepTicks); a chord-like
// mode's notes instead each sustain for the column's own full quarter
// note (ticksPerQuarterNote), since they're sounded together rather than
// swept.
int sonificationNoteOffTick (int mode, int onTick, int stepTicks, int ticksPerQuarterNote) {
  return sonificationModeIsChordLike(mode) ? onTick + ticksPerQuarterNote : onTick + stepTicks;
}

// Live counterpart to NORMAL() (normal.pde): gathers every defined
// value across the currently loaded ensemble/climate scenarios
// (whichever currentDataSource is active) for one hour (i) of one
// merged-window column (j - STUDY.computeWrappedDayIndex()'s own
// convention, viewport2D.pde: j*dayIncrement recovers the real day
// offset, j_ADD spans the daysMergedCount-wide window merged around
// it), for one LAYER (layerId) - pooling across BOTH every scenario
// (k) AND every merged day (j_ADD) into one combined sample array
// before reducing it with NORMAL(), so a climate-archive/typical-year
// column's normals really are "computed from that plus/minus days",
// not just one representative day's own cross-scenario spread. Reads
// live STUDY/currentDataSource state (get_startK_endK(),
// getValue_currentDataSource()), so - like
// scenarioTickLabelStrideForDraw() (uiCaseBar.pde) - this one isn't
// unit-tested directly; sonification.pde's own pure functions and
// sonificationMelodyPitches() above are.
float[] sonificationGatherNormals (int i, int j, int layerId) {
  int[] startK_endK = get_startK_endK();
  int start_k = startK_endK[0];
  int end_k = startK_endK[1];
  int count_k = 1 + end_k - start_k;
  if (count_k < 0) count_k = 0;

  int daysMergedCount = STUDY.daysMergedCount;
  float[] raw = new float[count_k * daysMergedCount];
  int n = 0;

  for (int j_ADD = 0; j_ADD < daysMergedCount; j_ADD++) {
    int now_j = STUDY.computeWrappedDayIndex(j, j_ADD);
    for (int k = 0; k < count_k; k++) {
      int now_k = k + start_k;
      float v = getValue_currentDataSource(i, now_j, now_k, layerId);
      if (is_defined(v)) {
        raw[n] = v;
        n += 1;
      }
    }
  }

  float[] defined = new float[n];
  arrayCopy(raw, defined, n);
  return NORMAL(defined);
}

// The export's own first calendar day, as a short human-readable
// "Month Day" stamp - TIME.getDayText() (time.pde) fed exactly the
// expression viewport2D.pde's/viewport3D.pde's own date axes and
// openPerDayOutputFiles()'s own Raw/Norm/Probabilities filenames
// already use to turn a division index into a real date
// (STUDY.startDay*STUDY.dayIncrement+286+TIME.beginDay, passed in here
// as firstDayGenericIndex rather than read live, so this stays a plain
// function of its own arguments) - so a sonification file's own date
// tag always agrees with what the chart itself already shows for the
// exact same STUDY range. Climate data (Climate Engineering/Archive/
// Typical Year - dataID_climateEngineering and the two dataIDs above
// it) isn't tied to any one real year - TIME's own generic 366-day
// calendar (time.pde's own header comment) is exactly why
// TIME.getDayText() never carries a year to begin with - so its own
// stamp stays just "Month Day"; forecast/observation data (Ensemble
// Observation/NAEFS Forecast, the two dataIDs below
// dataID_climateEngineering) IS one specific real year's data, so year
// is appended for those two sources alone, taken as a separate
// parameter (rather than read from the live TIME.year) for the same
// reason firstDayGenericIndex is.
String sonificationFirstDayStamp (float firstDayGenericIndex, int dataSource, int year) {
  String stamp = TIME.getDayText(firstDayGenericIndex);
  if (dataSource < dataID_climateEngineering) {
    stamp += " " + year;
  }
  return stamp;
}

// A short, plain-language title - "<city> <layer> Forecasts <date>",
// "<city> <layer> Observations <date>", or "<city> <layer> Climate
// Patterns" (no date) - for whoever opens a sonification export without
// the context the filename's own technical tag list assumes (days/step/
// merged/interval, sonificationExportFilenameStem() below). Deliberately
// much less detailed than that filename: just enough to say what city,
// what's being measured, and whether it's a real-dated forecast/
// observation or one of the three sources with no single real year
// (dataID_climateEngineering and the two dataIDs above it,
// sonificationFirstDayStamp()'s own comment on the same split) -
// nothing about the exact day range, step, or hour interval, which stay
// in the filename for whoever needs them. Spliced into the exported
// MusicXML as <movement-title> (exportSonificationMusicXML.pde) and
// read back out of it by render_sonification_video.py (.github/scripts)
// to caption the rendered video - not meant to be unique the way the
// filename is (every mode/run under the same city-layer-source-date
// shares one title), just legible at a glance.
String sonificationTitle (int dataSource, int year) {
  String verb;
  if (dataSource == dataID_ensembleForecast) {
    verb = "Forecasts";
  } else if (dataSource == dataID_ensembleObservation) {
    verb = "Observations";
  } else {
    verb = "Climate Patterns";
  }

  String title = STATION.getCity() + " " + CurrentLayer_descriptions[Language_EN] + " " + verb;
  if (dataSource < dataID_climateEngineering) {
    String firstDayStamp = sonificationFirstDayStamp(STUDY.startDay * STUDY.dayIncrement + 286 + TIME.beginDay, dataSource, year);
    title += " " + firstDayStamp;
  }
  return title;
}

// Shared file-name stem (Folder_Export's own path, no extension) for
// this mode's own sonification exports - exportSonificationMidi()/
// exportSonificationMusicXML() below each just append their own
// extension (.mid/.musicxml) to it, and sonificationHeaderPngFilename()
// (exportSonificationMusicXML.pde) reuses this exact same stem for its
// own renamed copy of the piano-roll screenshot (.png) - so the three
// files belonging to one mode's own export always share one name up to
// the extension, instead of each independently rebuilding (and
// potentially drifting from) the same tag list. Reads live STUDY/
// currentDataSource/STATION/TIME/CurrentLayer_descriptions state
// directly, same as exportSonificationMidi()/exportSonificationMusicXML()
// themselves already do - not unit-tested directly for that reason
// (sonificationGatherNormals()'s own comment above explains the same
// split).
String sonificationExportFilenameStem (int mode, int melodyShape) {
  String firstDayStamp = sonificationFirstDayStamp(STUDY.startDay * STUDY.dayIncrement + 286 + TIME.beginDay, currentDataSource, TIME.year);
  return Folder_Export + "/" + ProjectName + "_" + databaseString[currentDataSource] + "_" + STATION.getCity() + "_" + CurrentLayer_descriptions[Language_EN] + "_sonification_" + sonificationModeName(mode) + sonificationMelodyShapeFilenameTag(mode, melodyShape)
    + "_from_" + firstDayStamp + "_days" + STUDY.startDay + "-" + STUDY.endDay + "_step" + nf(STUDY.dayIncrement, 0, 1) + "_merged" + STUDY.daysMergedCount + "_interval" + STUDY.sonificationHourInterval;
}

// Old, single-argument signature kept as a plain delegate to the
// 2-argument version above with melodyShape fixed at SONIFICATION_
// MELODY_SHAPE_MIRROR - any existing caller/test built against the
// original signature keeps compiling and keeps producing the exact same
// filename it always did, unchanged by this option's addition (the
// Mirror tag is "", sonificationMelodyShapeFilenameTag()'s own comment
// above).
String sonificationExportFilenameStem (int mode) {
  return sonificationExportFilenameStem(mode, SONIFICATION_MELODY_SHAPE_MIRROR);
}

// Writes one Standard MIDI File (type 1 - one tempo track plus one note
// track, MidiSystem's own numbering) to Folder_Export, named after the
// project and the currently selected layer - same folder
// openPerDayOutputFiles() (viewport2D.pde) already writes the Raw/
// Norm/Probabilities text exporters' own per-day files into. Columns
// with no defined data that hour/division (every scenario undefined -
// NORMAL()'s own STAT_N_Min coming back FLOAT_undefined) are skipped
// entirely, rather than writing a meaningless melody/chord built from
// whatever stale/zero values would otherwise result. mode selects one
// of sonification.pde's own SONIFICATION_MODE_ABSOLUTE/_NORMALIZED/
// _OVERLAID/_OVERLAPPED/_CHORD/_CHORD3/_CHORD5 - a plain parameter,
// independent of Layout 9's own STUDY.sonificationMode visualization
// toggle (viewport2D.pde), since "Export Sonification > Well-Tempered
// Variations" (actions.pde) calls this once per mode (all seven),
// alongside exportSonificationMusicXML() (exportSonificationMusicXML.
// pde) once per mode too, regardless of whichever mode the piano roll
// currently happens to be showing.
void exportSonificationMidi (int mode, int melodyShape) {
  isFileOperationInProgress = true;

  LAYER currentLayer = allLayers[currentLayerId];
  float[] layerRange = sonificationLayerRange(currentLayer.verticalUnitScale, currentLayer.verticalUnitOffset, currentLayer.verticalNegativePadding);
  float layerRangeLow = layerRange[0];
  float layerRangeHigh = layerRange[1];

  int ticksPerQuarterNote = 96; // divisible by every mode's own step count (8 for Absolute/Normalized/Overlaid - SONIFICATION_MELODY_SUBDIVISIONS's own value, either shape, since SONIFICATION_MELODY_LANE_ORDER_ASCENT is the same length - 4 for Overlapped, 3 for Chord), with enough resolution to spare
  int stepTicks = sonificationMelodyStepTicks(ticksPerQuarterNote, sonificationLaneOrderForMode(mode, melodyShape).length);
  int velocity = 90;

  javax.sound.midi.Sequence sequence;
  try {
    sequence = new javax.sound.midi.Sequence(javax.sound.midi.Sequence.PPQ, ticksPerQuarterNote);
  } catch (javax.sound.midi.InvalidMidiDataException e) {
    isFileOperationInProgress = false;
    return;
  }
  javax.sound.midi.Track track = sequence.createTrack();

  int microsecondsPerQuarterNote = round(60000000.0 / SONIFICATION_TEMPO_BPM);
  byte[] tempoData = {
    (byte) ((microsecondsPerQuarterNote >> 16) & 0xFF),
    (byte) ((microsecondsPerQuarterNote >> 8) & 0xFF),
    (byte) (microsecondsPerQuarterNote & 0xFF)
  };
  try {
    javax.sound.midi.MetaMessage tempoMessage = new javax.sound.midi.MetaMessage();
    tempoMessage.setMessage(0x51, tempoData, tempoData.length);
    track.add(new javax.sound.midi.MidiEvent(tempoMessage, 0));
  } catch (javax.sound.midi.InvalidMidiDataException e) {
    // Nothing sensible to recover into - a missing tempo meta-event
    // just leaves the file at MIDI's own implicit 120bpm default, which
    // is SONIFICATION_TEMPO_BPM's own value anyway (sonification.pde's
    // own header comment).
  }

  int columnIndex = 0;

  for (int j = STUDY.startDay; j < STUDY.endDay; j++) {
    for (int i = 0; i < 24; i += STUDY.sonificationHourInterval) {
      float[] normals = sonificationGatherNormals(i, j, currentLayerId);

      if (is_defined(normals[STAT_N_Min])) {
        int[] pitches = sonificationColumnPitches(normals, mode, melodyShape, layerRangeLow, layerRangeHigh);
        int columnStartTick = sonificationColumnStartTick(columnIndex, ticksPerQuarterNote);

        // pitches is voicesPerStep notes wide per step (2 for Overlaid/
        // Overlapped, 1 for every other mode - sonificationColumnPitches()'s
        // own comment) - dividing pitches.length back down by it
        // recovers the true step count, so sonificationNoteOnTick()/
        // OffTick() below are still keyed on the actual step (0..7 for
        // Overlaid, 0..3 for Overlapped, or 0..2 for Chord), not this
        // array's own, possibly-doubled index; every voice at a step
        // shares that exact same onTick/offTick, since both modes'
        // whole point is sounding both readings together rather than
        // staggering them.
        int voicesPerStep = sonificationVoicesPerStep(mode);
        int stepCount = pitches.length / voicesPerStep;

        for (int step = 0; step < stepCount; step++) {
          int onTick = sonificationNoteOnTick(mode, step, columnStartTick, stepTicks);
          int offTick = sonificationNoteOffTick(mode, onTick, stepTicks, ticksPerQuarterNote);

          for (int voice = 0; voice < voicesPerStep; voice++) {
            int pitch = pitches[step * voicesPerStep + voice];

            try {
              javax.sound.midi.ShortMessage noteOn = new javax.sound.midi.ShortMessage();
              noteOn.setMessage(javax.sound.midi.ShortMessage.NOTE_ON, 0, pitch, velocity);
              track.add(new javax.sound.midi.MidiEvent(noteOn, onTick));

              javax.sound.midi.ShortMessage noteOff = new javax.sound.midi.ShortMessage();
              noteOff.setMessage(javax.sound.midi.ShortMessage.NOTE_OFF, 0, pitch, 0);
              track.add(new javax.sound.midi.MidiEvent(noteOff, offTick));
            } catch (javax.sound.midi.InvalidMidiDataException e) {
              // A malformed note (pitch/velocity outside MIDI's own 0-127
              // range) would throw here - sonifyPitchOptionA()/B() both
              // already constrain() into [SONIFICATION_C0_MIDI,
              // SONIFICATION_C8_MIDI], a subset of that range, so this is
              // defensive, not an expected path. Skip just this one note
              // rather than abandoning the whole export over it.
            }
          }
        }
      }

      columnIndex += 1;
    }
  }

  // Each of the 3 modes gets its own filename (rather than overwriting a
  // single shared "..._sonification.mid") so running one mode right
  // after another - the obvious thing to do, with all three sitting
  // right next to each other in the menu (uiMenuBar.pde) - still leaves
  // every file on disk to compare, instead of a later run silently
  // clobbering an earlier one. The same reasoning extends to the
  // STUDY-range tag appended below: STUDY.startDay/endDay/dayIncrement/
  // daysMergedCount all change which columns actually get sonified (the
  // main loop above reads every one of them, directly or via
  // sonificationGatherNormals()'s own daysMergedCount-pooling), so two
  // exports of the same layer/mode taken under different Case Bar
  // settings land as two distinct, individually traceable files instead
  // of one silently overwriting the other - the file's own name is then
  // enough on its own to know which STUDY window it came from, without
  // having to still have that project open to check. databaseString[
  // currentDataSource] (globalVariables.pde - "Ensemble Observation",
  // "NAEFS Forecast", "Climate Engineering", "Climate Archive", or
  // "Climate Typical Year") and STATION.getCity() are folded in for the
  // same reason: openPerDayOutputFiles()'s own raw/normal/probability
  // export filenames (viewport2D.pde) already tag themselves with both,
  // since the actual numbers a weather layer sonifies depend on which
  // data source and station they came from, not just which layer/mode/
  // STUDY window - two exports of the same layer/mode/range pulled from
  // different forecasts or stations should land as two distinct files
  // too, not just overwrite one another. The "_from<stamp>" tag right
  // before it (sonificationFirstDayStamp() above) answers what the
  // "_days0-12"-style index range above doesn't by itself: which actual
  // calendar day that range starts on - "days0-12" alone means nothing
  // without still having the project open to know what STUDY.
  // dayIncrement/TIME.beginDay were at export time, so the real first
  // day is folded straight into the filename instead. The stem itself
  // (everything but this ".mid") is shared with exportSonificationMusicXML()'s
  // own .musicxml and sonificationHeaderPngFilename()'s own .png for the
  // exact same mode/export - sonificationExportFilenameStem() above.
  String midiFilename = sonificationExportFilenameStem(mode, melodyShape) + ".mid";
  try {
    javax.sound.midi.MidiSystem.write(sequence, 1, new File(midiFilename));
    // Same "\nFile created:<path>" wording exportTopojson()/exportKml()
    // (this codebase) already print right after their own successful
    // write - printed only here, inside the try, so a failed write
    // (caught below) is never reported as if it had succeeded.
    println("\nFile created:" + midiFilename);
  } catch (java.io.IOException e) {
    // Nothing sensible to recover into here either - the same "let the
    // surrounding UI/export-folder conventions handle a failed write"
    // posture every other export*.pde file in this app already takes
    // (none of them retries or separately reports a write failure).
  }

  isFileOperationInProgress = false;
}

// Old, single-argument signature kept as a plain delegate to the
// 2-argument version above with melodyShape fixed at SONIFICATION_
// MELODY_SHAPE_MIRROR - any existing caller/test built against the
// original signature keeps compiling and keeps writing exactly the file
// it always did, unchanged by this option's addition.
void exportSonificationMidi (int mode) {
  exportSonificationMidi(mode, SONIFICATION_MELODY_SHAPE_MIRROR);
}

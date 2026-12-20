import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeAll;
import static org.junit.jupiter.api.Assertions.*;

class ExportSonificationMusicXMLTest {

  private static solarchvision_bim app;

  @BeforeAll
  static void setUp () {
    app = new solarchvision_bim();
  }

  // Same synthetic day ExportSonificationMidiTest's own syntheticNormals()
  // uses - Min=-10, Leaning Low=-5, Well-tempered=0, Leaning High=5,
  // Max=10.
  private float[] syntheticNormals () {
    float[] normals = new float[9];
    normals[app.STAT_N_Min] = -10;
    normals[app.STAT_N_MidLow] = -5;
    normals[app.STAT_N_Middle] = 0;
    normals[app.STAT_N_MidHigh] = 5;
    normals[app.STAT_N_Max] = 10;
    return normals;
  }

  private int countOccurrences (String haystack, String needle) {
    int count = 0;
    int from = 0;
    while (true) {
      int at = haystack.indexOf(needle, from);
      if (at < 0) break;
      count += 1;
      from = at + needle.length();
    }
    return count;
  }

  @Test
  void noteDuration_isAnEighthNote_forEveryModeButChord () {
    assertEquals(1, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_ABSOLUTE, 2));
    assertEquals(1, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_NORMALIZED, 2));
    assertEquals(1, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_OVERLAID, 2));
  }

  @Test
  void noteDuration_chord_isAWholeNote_fillingTheMeasure () {
    // divisions=2 means a quarter note is 2 units, so a 4/4 measure is
    // 8 units - a whole note (divisions*4) fills it exactly, same as 8
    // eighth-note steps (divisions/2 each) do for Absolute/Normalized/
    // Overlaid, or 4 quarter-note steps (divisions each) do for
    // Overlapped.
    assertEquals(8, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_CHORD, 2));
  }

  @Test
  void noteDuration_chord3AndChord5_alsoWholeNotes_sameAsChord () {
    assertEquals(8, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_CHORD3, 2));
    assertEquals(8, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_CHORD5, 2));
  }

  @Test
  void noteDuration_overlapped_isAQuarterNote_fourFillingTheMeasure () {
    assertEquals(2, app.sonificationMusicXMLNoteDuration(app.SONIFICATION_MODE_OVERLAPPED, 2));
  }

  @Test
  void noteType_matchesEachModesOwnDuration () {
    assertEquals("eighth", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_ABSOLUTE));
    assertEquals("eighth", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_NORMALIZED));
    assertEquals("eighth", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_OVERLAID));
    assertEquals("quarter", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_OVERLAPPED));
    assertEquals("whole", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_CHORD));
    assertEquals("whole", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_CHORD3));
    assertEquals("whole", app.sonificationMusicXMLNoteType(app.SONIFICATION_MODE_CHORD5));
  }

  @Test
  void noteElement_naturalPitch_hasNoAlterElement () {
    String xml = app.sonificationMusicXMLNoteElement(60, 1, "eighth", 1, false); // C4
    assertTrue(xml.contains("<step>C</step>"));
    assertTrue(xml.contains("<octave>4</octave>"));
    assertFalse(xml.contains("<alter>"), "a natural note should carry no <alter> element at all");
    assertFalse(xml.contains("<chord/>"));
    assertTrue(xml.contains("<voice>1</voice>"));
    assertTrue(xml.contains("<duration>1</duration>"));
    assertTrue(xml.contains("<type>eighth</type>"));
  }

  @Test
  void noteElement_blackKeyPitch_isSpelledAsAFlat () {
    String xml = app.sonificationMusicXMLNoteElement(61, 1, "eighth", 2, false); // Db4
    assertTrue(xml.contains("<step>D</step>"));
    assertTrue(xml.contains("<alter>-1</alter>"));
    assertTrue(xml.contains("<octave>4</octave>"));
    assertTrue(xml.contains("<voice>2</voice>"));
  }

  @Test
  void noteElement_chordNote_carriesTheChordMarker () {
    String xml = app.sonificationMusicXMLNoteElement(67, 8, "whole", 1, true); // G4, as a chord note
    assertTrue(xml.contains("<chord/>"));
    assertTrue(xml.contains("<type>whole</type>"));
  }

  @Test
  void measure_normalized_writesEightEighthNotes_oneVoice_noBackup () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_NORMALIZED, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_NORMALIZED, 2, true);

    assertEquals(8, countOccurrences(xml, "<note>"));
    assertEquals(8, countOccurrences(xml, "<type>eighth</type>"));
    assertEquals(0, countOccurrences(xml, "<chord/>"));
    assertEquals(0, countOccurrences(xml, "<backup>"));
    assertEquals(8, countOccurrences(xml, "<voice>1</voice>"));
    assertTrue(xml.contains("<measure number=\"1\">"));
    assertTrue(xml.contains("<divisions>2</divisions>"));
    assertTrue(xml.contains("<key><fifths>0</fifths></key>"), "every export stays in plain C major - no key detection");
  }

  @Test
  void measure_overlaid_writesTwoVoicesOfEightNotesEach_withABackupBetweenThem () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_OVERLAID, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_OVERLAID, 2, false);

    assertEquals(16, countOccurrences(xml, "<note>"));
    assertEquals(8, countOccurrences(xml, "<voice>1</voice>"));
    assertEquals(8, countOccurrences(xml, "<voice>2</voice>"));
    assertEquals(1, countOccurrences(xml, "<backup>"));
    // The backup must rewind by exactly one full measure's worth (8
    // eighth-note steps at duration 1 each) so voice 2 starts back at
    // the measure's own beginning, not wherever voice 1 left off.
    assertTrue(xml.contains("<backup>\n        <duration>8</duration>\n      </backup>"));
    assertEquals(0, countOccurrences(xml, "<attributes>"), "includeAttributes=false should omit the block entirely");
  }

  @Test
  void measure_overlapped_writesTwoVoicesOfFourQuarterNotesEach_withABackupBetweenThem () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_OVERLAPPED, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_OVERLAPPED, 2, false);

    assertEquals(8, countOccurrences(xml, "<note>"));
    assertEquals(8, countOccurrences(xml, "<type>quarter</type>"));
    assertEquals(4, countOccurrences(xml, "<voice>1</voice>"));
    assertEquals(4, countOccurrences(xml, "<voice>2</voice>"));
    assertEquals(1, countOccurrences(xml, "<backup>"));
    // 4 steps at duration 2 (a quarter note, divisions=2) each still add
    // up to one full measure (8 units), same total the 8-eighth-note
    // Overlaid measure's own backup rewinds by.
    assertTrue(xml.contains("<backup>\n        <duration>8</duration>\n      </backup>"));
    assertEquals(0, countOccurrences(xml, "<attributes>"), "includeAttributes=false should omit the block entirely");
  }

  @Test
  void measure_chord_writesOneWholeNoteChord_firstNotePlainRestMarked () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_CHORD, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_CHORD, 2, true);

    assertEquals(3, countOccurrences(xml, "<note>"));
    assertEquals(3, countOccurrences(xml, "<type>whole</type>"));
    assertEquals(3, countOccurrences(xml, "<duration>8</duration>"));
    assertEquals(2, countOccurrences(xml, "<chord/>"), "every note but the chord's first should carry <chord/>");
    assertEquals(3, countOccurrences(xml, "<voice>1</voice>"), "a block chord is one voice, not one per note");
    assertEquals(0, countOccurrences(xml, "<backup>"));
  }

  @Test
  void measure_chord3_writesOneWholeNoteChord_sameShapeAsChord_justDifferentPitches () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_CHORD3, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_CHORD3, 2, true);

    assertEquals(3, countOccurrences(xml, "<note>"));
    assertEquals(3, countOccurrences(xml, "<type>whole</type>"));
    assertEquals(3, countOccurrences(xml, "<duration>8</duration>"));
    assertEquals(2, countOccurrences(xml, "<chord/>"), "every note but the chord's first should carry <chord/>");
    assertEquals(3, countOccurrences(xml, "<voice>1</voice>"), "a block chord is one voice, not one per note");
    assertEquals(0, countOccurrences(xml, "<backup>"));
  }

  @Test
  void measure_chord5_writesOneWholeNoteChord_fiveNotesIncludingMinAndMax () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_CHORD5, -30, 40);
    String xml = app.sonificationMusicXMLMeasure(1, pitches, app.SONIFICATION_MODE_CHORD5, 2, true);

    assertEquals(5, countOccurrences(xml, "<note>"));
    assertEquals(5, countOccurrences(xml, "<type>whole</type>"));
    assertEquals(5, countOccurrences(xml, "<duration>8</duration>"));
    assertEquals(4, countOccurrences(xml, "<chord/>"), "every note but the chord's first should carry <chord/>");
    assertEquals(5, countOccurrences(xml, "<voice>1</voice>"), "a block chord is one voice, not one per note");
    assertEquals(0, countOccurrences(xml, "<backup>"));
  }

  @Test
  void creditImage_null_producesNoCreditBlockAtAll () {
    assertEquals("", app.sonificationMusicXMLCreditImage(null));
  }

  @Test
  void creditImage_emptyString_producesNoCreditBlockAtAll () {
    assertEquals("", app.sonificationMusicXMLCreditImage(""));
  }

  @Test
  void creditImage_withAFilename_referencesItAsAnExternalSource () {
    String xml = app.sonificationMusicXMLCreditImage("Project_Toronto_Temperature_sonification_absolute_from_01-01_days0-12_step1_merged1.png");
    assertTrue(xml.contains("<credit page=\"1\">"));
    assertTrue(xml.contains("<credit-image"));
    assertTrue(xml.contains("source=\"Project_Toronto_Temperature_sonification_absolute_from_01-01_days0-12_step1_merged1.png\""));
    assertFalse(xml.contains("<image-data"), "MusicXML's credit-image only ever references an external file - it never embeds bytes inline");
  }

  @Test
  void headerPngFilename_returnsNull_whenNoScreenshotHasEverBeenSaved () {
    // A fresh app instance has never run "Save PNG Time Graph", so
    // lastSavedStudyPNG (saveImage.pde) is still null - sonificationHeaderPngFilename()
    // must short-circuit on that rather than trying (and failing) to
    // copy a null path, so a mode exported without ever capturing a
    // screenshot still gets a plain, headerless score rather than an
    // exception.
    assertNull(app.lastSavedStudyPNG, "precondition: no screenshot captured yet in this test's app instance");
    assertNull(app.sonificationHeaderPngFilename(app.SONIFICATION_MODE_ABSOLUTE));
  }
}

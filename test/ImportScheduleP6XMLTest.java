import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

// import_schedule_P6XML() (importP6xml.pde) - independently implemented
// against Oracle's own published, non-copyrightable PMXML field names,
// no XSD involved (that file's own header comment). Every fixture below
// is a small, self-authored XML document built only from plain element
// names ("WBS", "ObjectId", "Activity", "Relationship", ...) to exercise
// the parser, not a copy of any real exported file.
class ImportScheduleP6XMLTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  private Path xmlFile (String body) throws IOException {
    Path f = Files.createTempFile("p6xml-test", ".xml");
    Files.writeString(f, body);
    return f;
  }

  private static String pmxml (String body) {
    return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
        + "<APIBusinessObjects xmlns=\"http://xmlns.oracle.com/Primavera/P6/V23/API/BusinessObjects\">"
        + "<Project>" + body + "</Project>"
        + "</APIBusinessObjects>";
  }

  @Test
  void wbsHierarchy_parentChildResolvesByObjectId () throws IOException {
    Path f = xmlFile(pmxml(
      "<WBS><ObjectId>1</ObjectId><Code>SITE</Code><Name>Site Work</Name></WBS>"
      + "<WBS><ObjectId>2</ObjectId><Code>EXC</Code><Name>Excavation</Name><ParentObjectId>1</ParentObjectId></WBS>"
    ));

    solarchvision_bim.P6XmlImportResult result = app.import_schedule_P6XML(f.toString());

    assertEquals(2, result.wbsImported);
    assertEquals(2, app.allWbsNodes.num);
    // find the child by its own code, since import order isn't asserted elsewhere
    int child = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) if ("EXC".equals(app.allWbsNodes.getCode(i))) child = i;
    assertTrue(child >= 0);
    int parent = app.allWbsNodes.getParentIndex(child);
    assertTrue(parent >= 0);
    assertEquals("SITE", app.allWbsNodes.getCode(parent));
  }

  @Test
  void wbsWithUnresolvableParent_fallsBackToRoot () throws IOException {
    Path f = xmlFile(pmxml(
      "<WBS><ObjectId>2</ObjectId><Code>EXC</Code><Name>Excavation</Name><ParentObjectId>999</ParentObjectId></WBS>"
    ));

    app.import_schedule_P6XML(f.toString());

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(-1, app.allWbsNodes.getParentIndex(0)); // 999 doesn't exist in this file - left at root
  }

  @Test
  void activity_fieldsMapAndPercentCompleteScalesTo0_1 () throws IOException {
    Path f = xmlFile(pmxml(
      "<WBS><ObjectId>1</ObjectId><Code>SITE</Code><Name>Site Work</Name></WBS>"
      + "<Activity>"
      + "<ObjectId>100</ObjectId>"
      + "<Name>Pour Footings</Name>"
      + "<WBSObjectId>1</WBSObjectId>"
      + "<Status>TK_Active</Status>"
      + "<PlannedStartDate>2027-03-01T08:00:00</PlannedStartDate>"
      + "<PlannedFinishDate>2027-03-15</PlannedFinishDate>"
      + "<PercentComplete>35</PercentComplete>"
      + "</Activity>"
    ));

    solarchvision_bim.P6XmlImportResult result = app.import_schedule_P6XML(f.toString());

    assertEquals(1, result.activitiesImported);
    assertEquals(1, app.allActivities.num);
    assertEquals("Pour Footings", app.allActivities.getName(0));
    assertEquals("TK_Active", app.allActivities.getStatus(0));
    assertEquals(0.35f, app.allActivities.getCompletion(0), 0.0001f);
    assertTrue(app.allActivities.getWbsNodeIndex(0) >= 0); // resolved via WBSObjectId=1 -> the Site Work WBS above

    int[] start = new int[3];
    app.allActivities.ymdFromDays((int) app.allActivities.getScheduleStart(0), start);
    assertEquals(2027, start[0]);
    assertEquals(3, start[1]);
    assertEquals(1, start[2]);

    int[] finish = new int[3];
    app.allActivities.ymdFromDays((int) app.allActivities.getScheduleFinish(0), finish);
    assertEquals(2027, finish[0]);
    assertEquals(3, finish[1]);
    assertEquals(15, finish[2]);
  }

  @Test
  void activity_missingNameFallsBackToId () throws IOException {
    Path f = xmlFile(pmxml(
      "<Activity><ObjectId>100</ObjectId><Id>A1000</Id></Activity>"
    ));

    app.import_schedule_P6XML(f.toString());

    assertEquals("A1000", app.allActivities.getName(0));
  }

  @Test
  void relationship_resolvesPredecessorAndSuccessorByObjectId () throws IOException {
    Path f = xmlFile(pmxml(
      "<Activity><ObjectId>100</ObjectId><Name>Pour Footings</Name></Activity>"
      + "<Activity><ObjectId>200</ObjectId><Name>Frame Walls</Name></Activity>"
      + "<Relationship>"
      + "<PredecessorActivityObjectId>100</PredecessorActivityObjectId>"
      + "<SuccessorActivityObjectId>200</SuccessorActivityObjectId>"
      + "<Type>PR_FS</Type>"
      + "<Lag>16</Lag>"
      + "</Relationship>"
    ));

    solarchvision_bim.P6XmlImportResult result = app.import_schedule_P6XML(f.toString());

    assertEquals(1, result.linksImported);
    assertEquals(0, result.linksSkipped);
    assertEquals(1, app.allLinks.num);
    assertEquals(0, app.allLinks.getFromActivity(0)); // Pour Footings imported first -> index 0
    assertEquals(1, app.allLinks.getToActivity(0));
    assertEquals("FS", app.allLinks.getType(0));
    // 16 hours / 8-hour day (documented default-calendar assumption, importP6xml.pde's own header comment) = 2 days
    assertEquals(2f, app.allLinks.getLag(0), 0.0001f);
  }

  @Test
  void relationship_spelledOutTypeIsClassifiedCorrectly () throws IOException {
    Path f = xmlFile(pmxml(
      "<Activity><ObjectId>100</ObjectId><Name>A</Name></Activity>"
      + "<Activity><ObjectId>200</ObjectId><Name>B</Name></Activity>"
      + "<Relationship>"
      + "<PredecessorActivityObjectId>100</PredecessorActivityObjectId>"
      + "<SuccessorActivityObjectId>200</SuccessorActivityObjectId>"
      + "<Type>Start to Finish</Type>"
      + "</Relationship>"
    ));

    app.import_schedule_P6XML(f.toString());

    assertEquals("SF", app.allLinks.getType(0));
    assertEquals(0f, app.allLinks.getLag(0), 0.0001f); // no <Lag> at all - defaults to 0
  }

  @Test
  void relationship_unresolvableEndIsSkippedAndCounted () throws IOException {
    Path f = xmlFile(pmxml(
      "<Activity><ObjectId>100</ObjectId><Name>A</Name></Activity>"
      + "<Relationship>"
      + "<PredecessorActivityObjectId>100</PredecessorActivityObjectId>"
      + "<SuccessorActivityObjectId>999</SuccessorActivityObjectId>" // not in this file
      + "<Type>FS</Type>"
      + "</Relationship>"
    ));

    solarchvision_bim.P6XmlImportResult result = app.import_schedule_P6XML(f.toString());

    assertEquals(0, result.linksImported);
    assertEquals(1, result.linksSkipped);
    assertEquals(0, app.allLinks.num);
  }

  @Test
  void importedActivities_getFreshPersistentIds_notP6ObjectId () throws IOException {
    // The one identity rule this whole file exists to uphold -
    // importP6xml.pde's own "IDENTITY" header comment: a P6 ObjectId is
    // never reused as our own persistentId.
    Path f = xmlFile(pmxml(
      "<Activity><ObjectId>100</ObjectId><Name>A</Name></Activity>"
    ));

    app.import_schedule_P6XML(f.toString());

    String persistentId = app.allActivities.getPersistentId(0);
    assertNotEquals("100", persistentId);
    assertTrue(persistentId.length() > 0);
  }

  @Test
  void importIsOneUndoStep () throws IOException {
    Path f = xmlFile(pmxml(
      "<WBS><ObjectId>1</ObjectId><Code>SITE</Code><Name>Site Work</Name></WBS>"
      + "<Activity><ObjectId>100</ObjectId><Name>A</Name><WBSObjectId>1</WBSObjectId></Activity>"
      + "<Activity><ObjectId>200</ObjectId><Name>B</Name></Activity>"
      + "<Relationship><PredecessorActivityObjectId>100</PredecessorActivityObjectId><SuccessorActivityObjectId>200</SuccessorActivityObjectId></Relationship>"
    ));

    app.seedScheduleHistory();
    app.import_schedule_P6XML(f.toString());

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(2, app.allActivities.num);
    assertEquals(1, app.allLinks.num);

    app.undoScheduleChange(); // one undo should revert the WHOLE import

    assertEquals(0, app.allWbsNodes.num);
    assertEquals(0, app.allActivities.num);
    assertEquals(0, app.allLinks.num);
  }

  @Test
  void unreadableFile_returnsZeroCountsRatherThanThrowing () throws IOException {
    Path f = xmlFile("not actually xml {{{");

    solarchvision_bim.P6XmlImportResult result = app.import_schedule_P6XML(f.toString());

    assertEquals(0, result.wbsImported);
    assertEquals(0, result.activitiesImported);
    assertEquals(0, result.linksImported);
  }
}

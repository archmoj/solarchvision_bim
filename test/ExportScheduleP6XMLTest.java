import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

// export_schedule_P6XML() (exportP6xml.pde) - the write-side counterpart
// to ImportScheduleP6XMLTest.java/importP6xml.pde. Covers the exporter
// directly (field mapping, deleted-Activity/dangling-Link skipping) and,
// in the round-trip tests at the bottom, feeds its own output straight
// back into import_schedule_P6XML() to confirm the two halves agree with
// each other - not a copy of or comparison against any real P6 file.
class ExportScheduleP6XMLTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  private Path tempXmlPath () throws IOException {
    Path f = Files.createTempFile("p6xml-export-test", ".xml");
    Files.delete(f); // saveXML() (Processing) creates it fresh - just need a free path
    return f;
  }

  @Test
  void emptySchedule_exportsZeroCounts () throws IOException {
    Path out = tempXmlPath();
    solarchvision_bim.P6XmlExportResult result = app.export_schedule_P6XML(out.toString());

    assertEquals(0, result.wbsExported);
    assertEquals(0, result.activitiesExported);
    assertEquals(0, result.linksExported);
    assertEquals(0, result.linksSkipped);
    assertTrue(Files.exists(out));
  }

  @Test
  void deletedActivity_isNotExported () throws IOException {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.markDeleted(a);

    Path out = tempXmlPath();
    solarchvision_bim.P6XmlExportResult result = app.export_schedule_P6XML(out.toString());

    assertEquals(0, result.activitiesExported);
  }

  @Test
  void linkTouchingADeletedActivity_isSkippedNotExported () throws IOException {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allActivities.markDeleted(b);

    Path out = tempXmlPath();
    solarchvision_bim.P6XmlExportResult result = app.export_schedule_P6XML(out.toString());

    assertEquals(1, result.activitiesExported); // only A
    assertEquals(0, result.linksExported);
    assertEquals(1, result.linksSkipped);
  }

  // --- Round trip: export(), then import() the file back into a FRESH
  // app instance, and confirm the data survived intact. ---

  @Test
  void roundTrip_wbsHierarchyNameCodeAndParent () throws IOException {
    int root = app.allWbsNodes.create("1", "Site Work", -1);
    app.allWbsNodes.create("1.1", "Foundations", root);

    Path out = tempXmlPath();
    app.export_schedule_P6XML(out.toString());

    solarchvision_bim reimport = new solarchvision_bim();
    reimport.BaseFolder = app.BaseFolder;
    reimport.sketchPath();
    reimport.import_schedule_P6XML(out.toString());

    assertEquals(2, reimport.allWbsNodes.num);
    int newRoot = -1, newChild = -1;
    for (int i = 0; i < reimport.allWbsNodes.num; i++) {
      if (reimport.allWbsNodes.getName(i).equals("Site Work")) newRoot = i;
      if (reimport.allWbsNodes.getName(i).equals("Foundations")) newChild = i;
    }
    assertTrue(newRoot >= 0);
    assertTrue(newChild >= 0);
    assertEquals("1", reimport.allWbsNodes.getCode(newRoot));
    assertEquals(-1, reimport.allWbsNodes.getParentIndex(newRoot));
    assertEquals(newRoot, reimport.allWbsNodes.getParentIndex(newChild));
  }

  @Test
  void roundTrip_activityFieldsAndWbsMembership () throws IOException {
    int wbs = app.allWbsNodes.create("1", "Site Work", -1);
    int a = app.allActivities.create("Pour Footings", wbs);
    app.allActivities.setStatus(a, "In Progress");
    app.allActivities.setScheduleStart(a, app.allActivities.daysFromYMD(2026, 3, 1));
    app.allActivities.setScheduleFinish(a, app.allActivities.daysFromYMD(2026, 3, 15));
    app.allActivities.setCompletion(a, 0.4f);

    Path out = tempXmlPath();
    app.export_schedule_P6XML(out.toString());

    solarchvision_bim reimport = new solarchvision_bim();
    reimport.BaseFolder = app.BaseFolder;
    reimport.sketchPath();
    reimport.import_schedule_P6XML(out.toString());

    assertEquals(1, reimport.allActivities.num);
    assertEquals("Pour Footings", reimport.allActivities.getName(0));
    assertEquals("In Progress", reimport.allActivities.getStatus(0));
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 1), reimport.allActivities.getScheduleStart(0), 0.001);
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 15), reimport.allActivities.getScheduleFinish(0), 0.001);
    assertEquals(0.4f, reimport.allActivities.getCompletion(0), 0.001);
    assertEquals(0, reimport.allActivities.getWbsNodeIndex(0)); // the one WBS node, reimported first
  }

  @Test
  void roundTrip_relationshipTypeAndLag () throws IOException {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "SS", 2); // 2 days lead/lag

    Path out = tempXmlPath();
    app.export_schedule_P6XML(out.toString());

    solarchvision_bim reimport = new solarchvision_bim();
    reimport.BaseFolder = app.BaseFolder;
    reimport.sketchPath();
    reimport.import_schedule_P6XML(out.toString());

    assertEquals(1, reimport.allLinks.num);
    assertEquals("SS", reimport.allLinks.getType(0));
    assertEquals(2.0f, reimport.allLinks.getLag(0), 0.01); // 2 days -> 16h on export -> /8 back to 2 days on import
    assertEquals(0, reimport.allLinks.getFromActivity(0));
    assertEquals(1, reimport.allLinks.getToActivity(0));
  }

  @Test
  void roundTrip_unsetDates_stayUnset () throws IOException {
    app.allActivities.create("No Dates Yet", -1);

    Path out = tempXmlPath();
    app.export_schedule_P6XML(out.toString());

    solarchvision_bim reimport = new solarchvision_bim();
    reimport.BaseFolder = app.BaseFolder;
    reimport.sketchPath();
    reimport.import_schedule_P6XML(out.toString());

    assertEquals(0, reimport.allActivities.getScheduleStart(0), 0.001);
    assertEquals(0, reimport.allActivities.getScheduleFinish(0), 0.001);
  }
}

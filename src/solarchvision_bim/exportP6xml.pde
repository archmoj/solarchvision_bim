// Exports WbsNodes/Activities/Links (wbsNodes.pde/activities.pde/
// links.pde) as a Primavera P6 "Project Export XML" (PMXML) file - the
// write-side counterpart to importP6xml.pde, whose own header comment
// named this ("Export (writing a PMXML file back out) is a separate,
// later step, not attempted here") as deliberately out of scope for v1.
//
// INDEPENDENTLY IMPLEMENTED, NO ORACLE XSD INVOLVED - same basis as
// importP6xml.pde's own header comment: this writes plain child
// elements using Oracle's own PUBLISHED, non-copyrightable field names
// ("ObjectId", "WBSObjectId", "PercentComplete", etc.), with Processing's
// own generic XML class (saveXML()), the same tool every other XML
// exporter in this app already uses (exportCitygml.pde). No XSD is read
// or required to produce a file; nothing here validates the output
// against Oracle's schema, only against importP6xml.pde's own tolerant
// reader (see ROUND-TRIP below).
//
// SHAPE: child ELEMENTS, not attributes - <ObjectId>3</ObjectId>, not
// ObjectId="3" - unlike this app's OWN project-save XML (saveProject.pde/
// activities.pde's own to_XML(), which uses XML_setInt()/XML_setString()
// to write attributes on a compact <item> element). Real PMXML, and
// importP6xml.pde's own p6xmlChildText()/p6xmlChild() readers, both
// expect one child element per field - this exporter follows that shape
// (p6xmlAddChildText()/p6xmlAddChildFloat() below), not this app's own
// internal convention. See the "project's own XML save vs P6 XML" design
// discussion this session for the fuller contrast between the two
// formats.
//
// ROUND-TRIP, NOT A FAITHFUL P6 EXPORT: this writes exactly the fields
// this app actually has - the same v1 scope importP6xml.pde's own header
// comment lists (WBS hierarchy name/code/parent; Activity name/WBS
// membership/status/dates/percent complete; Relationship predecessor/
// successor/type/lag) - and nothing P6 itself would also expect
// (Calendars, resources, assignments, activity codes, costs, ...). A
// file this writes will re-import cleanly through this app's own
// import_schedule_P6XML() (importP6xml.pde) with no data loss round-
// trip for every field it carries, but is not a substitute for a real
// P6 export and may not be a complete/valid PMXML file by Oracle's own
// stricter consumers' standards.
//
// OBJECTIDS: freshly generated here, one counter per object type
// (p6xmlExportNextObjectId() below) - WBS/Activity/Relationship each
// get their own separate numbering starting at 1, since importP6xml.pde
// resolves WBSObjectId/PredecessorActivityObjectId/etc. against
// per-type maps (wbsByObjectId/activityByObjectId) that never cross-
// reference each other's id space, so there is no requirement (here or
// on the way back in) that these be globally unique across types, only
// unique and stable within one export pass. This app's own persistentId
// (activities.pde) is NOT reused as the ObjectId - same reason
// importP6xml.pde's own "IDENTITY" comment gives for not reusing a
// foreign ObjectId as persistentId on the way in: the two identity
// schemes serve different histories and have no reason to collide.
//
// SKIPS deleted (tombstoned, not yet purged) Activities - isDeleted()
// (activities.pde) - the same "only ever export what's actually live"
// filter exportGeojson.pde's own getVisibility()<=0 skip applies for
// hidden geometry. A Relationship touching a skipped Activity is skipped
// too (both ends must resolve to an exported ObjectId), counted the same
// way importP6xml.pde's own linksSkipped counts an unresolvable
// Relationship on the way in.
//
// DATES: this app's own day-count floats (Activities.ymdFromDays(),
// activities.pde) are formatted back to PMXML's own "yyyy-MM-dd" string
// form (p6xmlExportFormatDate() below) - the exact inverse of
// importP6xml.pde's own p6xmlParseDateToDays(). A date whose day-count
// is 0 (this app's own "not set" sentinel - activities.pde's own header
// comment) is left out of the file entirely, the same "absent means not
// set" contract p6xmlParseDateToDays() itself relies on when reading a
// file back.
//
// LAG: the inverse of importP6xml.pde's own p6xmlLagDays() - this app's
// day-count lag is multiplied by 8 (the same explicit, documented
// 8-hour-working-day assumption, not a real calendar conversion) to
// produce the plain-number-of-hours PMXML itself expects. See
// importP6xml.pde's own "LAG UNITS" comment for why no better general
// conversion is available without calendar import (not built yet).

// One running ObjectId counter per object type - reset at the start of
// every export call (p6xmlExportObjectIdCounters, below), not a
// persistent field, since each exported file is its own self-contained
// id space (this method's own header comment, "OBJECTIDS").
class P6XmlExportObjectIdCounters {
  int wbs = 1;
  int activity = 1;
  int relationship = 1;
}

// Adds <tag>value</tag> as a real child element (not an attribute - this
// file's own header comment, "SHAPE") - skipped entirely when value is
// empty, matching importP6xml.pde's own "absent == not set/unknown"
// reading convention, so an export/import round trip never introduces a
// spurious empty element a real PMXML consumer wasn't expecting either.
void p6xmlAddChildText (XML parent, String tag, String value) {
  if (value == null || value.length() == 0) return;
  XML child = parent.addChild(tag);
  child.setContent(value);
}

void p6xmlAddChildFloat (XML parent, String tag, float value) {
  p6xmlAddChildText(parent, tag, str(value));
}

// Inverse of importP6xml.pde's own p6xmlParseDateToDays() - "" (this
// file's own p6xmlAddChildText() then omits the element) for the 0
// "not set" sentinel, otherwise a plain "yyyy-MM-dd".
String p6xmlExportFormatDate (float days) {
  if (days == 0) return "";
  int[] ymd = new int[3];
  allActivities.ymdFromDays((int) days, ymd);
  return nf(ymd[0], 4) + "-" + nf(ymd[1], 2) + "-" + nf(ymd[2], 2);
}

// Inverse of importP6xml.pde's own p6xmlRelationshipType() - picks the
// one spelled-out form that classifier checks for each code, so a file
// this exporter writes classifies back to the exact same type on
// reimport (importP6xml.pde's own p6xmlRelationshipType() checks
// Start-to-Finish/Finish-to-Finish/Start-to-Start before falling through
// to its own "FS" default, which "Finish to Start" also lands on even
// if matched less directly).
String p6xmlExportRelationshipTypeLabel (String type) {
  if (type.equals("SF")) return "Start to Finish";
  if (type.equals("FF")) return "Finish to Finish";
  if (type.equals("SS")) return "Start to Start";
  return "Finish to Start"; // covers "FS" and any unrecognized value - same default importP6xml.pde's own classifier falls back to
}

// Plain counts, mirroring P6XmlImportResult (importP6xml.pde) - this
// exporter's own caller (console command/menu action) reports these
// back the same way import's own caller does, rather than this function
// popping its own dialog/summary.
class P6XmlExportResult {
  int wbsExported;
  int activitiesExported;
  int linksExported;
  int linksSkipped; // predecessor and/or successor Activity was deleted (tombstoned), so not exported
}

// Writes allWbsNodes/allActivities/allLinks out as filename, in PMXML
// shape (this file's own header comment, "SHAPE"/"ROUND-TRIP").
// Read-only over the Schedule - no beginScheduleChange()/
// endScheduleChange() needed, unlike import_schedule_P6XML() (which
// mutates the Schedule and so needs one undo step wrapping all of it).
P6XmlExportResult export_schedule_P6XML (String Filename) {
  P6XmlExportResult result = new P6XmlExportResult();

  P6XmlExportObjectIdCounters ids = new P6XmlExportObjectIdCounters();

  XML root = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");
  root.setName("APIBusinessObjects");

  XML project = root.addChild("Project");
  p6xmlAddChildText(project, "ObjectId", "1");
  p6xmlAddChildText(project, "Name", ProjectName);

  // WBS - written parent-first (root nodes before any node that
  // references one as its own ParentObjectId), same order this app's
  // own flat parentIndex array is naturally built in by create()
  // (wbsNodes.pde only ever appends, and setParentIndex()/reparent()
  // can't introduce a forward reference to a not-yet-created node) -
  // importP6xml.pde's own importer tolerates either order regardless
  // (its own two-pass "collect then resolve parents" shape), so this
  // ordering is for human readability of the file, not a requirement.
  String[] wbsObjectId = new String[allWbsNodes.num];
  for (int w = 0; w < allWbsNodes.num; w++) {
    wbsObjectId[w] = str(ids.wbs++);

    XML wbsEl = project.addChild("WBS");
    p6xmlAddChildText(wbsEl, "ObjectId", wbsObjectId[w]);
    p6xmlAddChildText(wbsEl, "Code", allWbsNodes.getCode(w));
    p6xmlAddChildText(wbsEl, "Name", allWbsNodes.getName(w));
    int parentIndex = allWbsNodes.getParentIndex(w);
    if (parentIndex >= 0 && parentIndex < allWbsNodes.num) {
      p6xmlAddChildText(wbsEl, "ParentObjectId", wbsObjectId[parentIndex]);
    }
    result.wbsExported++;
  }

  // Activities - deleted (tombstoned) ones skipped (this file's own
  // header comment, "SKIPS"). activityObjectId[a] stays null for a
  // skipped Activity, so the Relationship pass below can tell a skipped
  // end apart from an exported one.
  String[] activityObjectId = new String[allActivities.num];
  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;

    activityObjectId[a] = str(ids.activity++);

    XML activityEl = project.addChild("Activity");
    p6xmlAddChildText(activityEl, "ObjectId", activityObjectId[a]);
    p6xmlAddChildText(activityEl, "Name", allActivities.getName(a));
    int wbsIndex = allActivities.getWbsNodeIndex(a);
    if (wbsIndex >= 0 && wbsIndex < allWbsNodes.num) {
      p6xmlAddChildText(activityEl, "WBSObjectId", wbsObjectId[wbsIndex]);
    }
    p6xmlAddChildText(activityEl, "Status", allActivities.getStatus(a));
    p6xmlAddChildText(activityEl, "PlannedStartDate", p6xmlExportFormatDate(allActivities.getScheduleStart(a)));
    p6xmlAddChildText(activityEl, "PlannedFinishDate", p6xmlExportFormatDate(allActivities.getScheduleFinish(a)));
    p6xmlAddChildText(activityEl, "ActualStartDate", p6xmlExportFormatDate(allActivities.getActualStart(a)));
    p6xmlAddChildText(activityEl, "ActualFinishDate", p6xmlExportFormatDate(allActivities.getActualFinish(a)));
    // Activities.completion is 0..1 (activities.pde); PMXML's own
    // PercentComplete is 0..100 - the exact inverse of importP6xml.pde's
    // own "/ 100.0" on the way in.
    p6xmlAddChildFloat(activityEl, "PercentComplete", allActivities.getCompletion(a) * 100.0);
    result.activitiesExported++;
  }

  // Relationships -> Links. Both ends must have actually been exported
  // above (i.e. not a deleted Activity) - counted as skipped otherwise,
  // same spirit as importP6xml.pde's own linksSkipped on the way in,
  // just facing the opposite direction (here, an end is missing because
  // this app chose not to export it, not because the source file never
  // defined it).
  for (int l = 0; l < allLinks.num; l++) {
    int fromIndex = allLinks.getFromActivity(l);
    int toIndex = allLinks.getToActivity(l);
    String fromObjectId = (fromIndex >= 0 && fromIndex < activityObjectId.length) ? activityObjectId[fromIndex] : null;
    String toObjectId = (toIndex >= 0 && toIndex < activityObjectId.length) ? activityObjectId[toIndex] : null;
    if (fromObjectId == null || toObjectId == null) {
      result.linksSkipped++;
      continue;
    }

    XML relEl = project.addChild("Relationship");
    p6xmlAddChildText(relEl, "ObjectId", str(ids.relationship++));
    p6xmlAddChildText(relEl, "PredecessorActivityObjectId", fromObjectId);
    p6xmlAddChildText(relEl, "SuccessorActivityObjectId", toObjectId);
    p6xmlAddChildText(relEl, "Type", p6xmlExportRelationshipTypeLabel(allLinks.getType(l)));
    // See this file's own header comment, "LAG" - the inverse of
    // importP6xml.pde's own p6xmlLagDays()'s "/ 8.0".
    p6xmlAddChildFloat(relEl, "Lag", allLinks.getLag(l) * 8.0);
    result.linksExported++;
  }

  saveXML(root, Filename);

  return result;
}

// Console-command/menu entry point - the same "build a default filename
// under Folder_Export3D, call the real exporter, println() a summary"
// shape every other format's own top-level export*() function already
// follows (exportGeojson()/exportCitygml()/exportKml() and the rest) -
// this is the one that extraCommands.pde's own __EXPORT_P6XML__() calls.
void exportP6xml () {

  // See isFileOperationInProgress's own comment (globalFunctions.pde) -
  // bare statement, one exit point below, cleared at this function's own
  // end, same convention exportGeojson()/exportCitygml() already follow.
  isFileOperationInProgress = true;

  String p6xmlFilename = Folder_Export3D + "/" + ProjectName + "_schedule.xml";

  P6XmlExportResult result = export_schedule_P6XML(p6xmlFilename);

  println(
    "\nFile created:" + p6xmlFilename
    + "\nWBS exported: " + result.wbsExported
    + "\nActivities exported: " + result.activitiesExported
    + "\nRelationships exported: " + result.linksExported
    + (result.linksSkipped > 0 ? ("\nRelationships skipped (touching a deleted Activity): " + result.linksSkipped) : "")
  );

  isFileOperationInProgress = false;
}

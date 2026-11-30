// Imports WBS/Activities/Relationships from a Primavera P6 "Project
// Export XML" (commonly called PMXML) file into this app's own
// WbsNodes/Activities/Links (wbsNodes.pde/activities.pde/links.pde) -
// the A1 roadmap step from the architecture discussion ("Could we
// import P6 XML? Is it free?"/"don't redistribute Oracle's XSD,
// implement independently").
//
// INDEPENDENTLY IMPLEMENTED, NO ORACLE XSD INVOLVED: this reads the
// file with Processing's own generic XML class (same as every other
// XML-based importer in this app - importCitygml.pde/importKml.pde/
// importDae.pde), matching element names this file lists by hand from
// Oracle's own PUBLISHED, non-copyrightable field documentation (plain
// identifiers - "ObjectId", "WBSObjectId", "PercentComplete", etc. -
// are facts about the format, not Oracle's copyrightable expression,
// the same distinction every other format importer here already
// relies on for its own spec). No XSD file - Oracle's or anyone
// else's - is read, shipped, or required at runtime; a well-formed
// PMXML file validates against this importer's own tolerant,
// hand-written expectations, not against any schema document.
//
// VERSION TOLERANCE: Oracle has shipped more than one PMXML field-name
// convention across P6 Professional/EPPM versions (e.g. "StartDate" in
// some exports, "PlannedStartDate" in others). Rather than target one
// exact version and reject every other, p6xmlChildTextAny() (below)
// tries a short list of known alternate tag names per field, in a
// fixed preference order, and simply uses whichever one the file
// actually has. A field present under none of its candidate names
// reads back as "" (text)/0 (date - this app's own "not set"
// convention, same as a native Activity's default - activities.pde's
// own header comment) rather than aborting the whole import.
//
// SCOPE, v1: WBS hierarchy (name/code/parent), Activity name/WBS
// membership/status/dates/percent complete, and Relationship
// predecessor/successor/type/lag - exactly the fields Activities.pde/
// Links.pde/WbsNodes.pde already have fields for. Calendars, resources,
// assignments, activity codes, costs, and every other PMXML object this
// app has no corresponding field for are simply never read - not
// counted as skipped, since nothing here claims to import them.
// Export (writing a PMXML file back out) is a separate, later step,
// not attempted here.
//
// IDENTITY: a P6 WBS/Activity's own <ObjectId> is P6's own database
// key, meaningful only within the exporting P6 instance - it is NEVER
// reused as this app's own index or persistentId (which must stay
// stable across this app's own purges/undo - activities.pde's own
// header comment on why a cross-history reference needs a real
// persistentId, not a foreign database key standing in for one). Each
// imported Activity gets a freshly generated persistentId
// (Activities.newPersistentId()) the same as one created by hand; the
// P6 ObjectId is used only transiently, during this one import pass,
// to resolve WBS parent/Activity WBS membership/Relationship
// predecessor-successor pairs that reference each other BY ObjectId
// within the same file.
//
// LAG UNITS: PMXML's own Relationship Lag field is a plain number with
// no unit of its own in the file (P6 interprets it against whichever
// calendar the relationship's own activities use). This app has no
// calendar import yet (Activities' own day-count dates are calendar-
// agnostic - activities.pde's own header comment), so there is no
// correct general conversion available here. p6xmlLagDays() documents
// and applies one explicit, visible assumption - an 8-hour working
// day, P6's own common default calendar - rather than silently
// guessing; a project on a different calendar will need its lag
// values corrected by hand after import. This is called out again in
// the import summary a caller prints/shows.

// ---------------------------------------------------------------------
// Minimal namespace-agnostic XML helpers - same shape as importCitygml.pde's
// own citygmlLocalName()/citygmlChild()/citygmlChildren() (that file's own
// header comment explains why a prefix/namespace-agnostic local-name
// match is needed rather than XML.getChild(String) directly: a real-world
// PMXML file commonly declares a default xmlns, and occasionally a
// prefixed one too, and Processing's own XML.getChild(String)/
// getChildren(String) require an exact (possibly prefixed) string).
// ---------------------------------------------------------------------

String p6xmlLocalName (XML el) {
  String name = (el == null) ? null : el.getName();
  if (name == null) return "";
  int colon = name.lastIndexOf(':');
  return (colon < 0) ? name : name.substring(colon + 1);
}

ArrayList<XML> p6xmlChildren (XML el, String localName) {
  ArrayList<XML> result = new ArrayList<XML>();
  if (el == null) return result;
  for (XML child : el.getChildren()) {
    if (p6xmlLocalName(child).equals(localName)) result.add(child);
  }
  return result;
}

XML p6xmlChild (XML el, String localName) {
  ArrayList<XML> matches = p6xmlChildren(el, localName);
  return (matches.size() > 0) ? matches.get(0) : null;
}

// Every descendant anywhere under root whose own local name matches -
// not just direct children - since WBS/Activity/Relationship can sit at
// different nesting depths across real exports (a plain <Project> child,
// nested one level deeper under a per-project wrapper, or - for WBS in
// particular - nested inside its own parent WBS rather than flat under
// Project). A flat, depth-agnostic collection sidesteps all of that: this
// importer does not need to know or assume the file's own nesting shape,
// only that these tag names exist somewhere under the root.
void p6xmlCollectAll (XML el, String localName, ArrayList<XML> out) {
  if (el == null) return;
  if (p6xmlLocalName(el).equals(localName)) out.add(el);
  for (XML child : el.getChildren()) {
    p6xmlCollectAll(child, localName, out);
  }
}

// First matching direct child's own text content, trimmed - "" (never
// null) when missing or empty, same "caller never null-checks" contract
// as citygmlAttr()'s own (importCitygml.pde).
String p6xmlChildText (XML el, String localName, String defaultValue) {
  XML child = p6xmlChild(el, localName);
  if (child == null) return defaultValue;
  String content = child.getContent();
  if (content == null) return defaultValue;
  content = content.trim();
  return (content.length() == 0) ? defaultValue : content;
}

// Tries each of candidateNames in order (see this file's own header
// comment on PMXML's own field-name version drift), returning the first
// one actually present and non-empty.
String p6xmlChildTextAny (XML el, String[] candidateNames, String defaultValue) {
  for (String name : candidateNames) {
    String v = p6xmlChildText(el, name, "");
    if (v.length() > 0) return v;
  }
  return defaultValue;
}

float p6xmlChildFloat (XML el, String localName, float defaultValue) {
  String v = p6xmlChildText(el, localName, "");
  if (v.length() == 0) return defaultValue;
  try { return Float.parseFloat(v); }
  catch (Exception e) { return defaultValue; }
}

// Parses an ISO-ish "yyyy-MM-dd..." date/datetime string (PMXML's own
// date format - a plain "2026-03-15" or a full "2026-03-15T08:00:00")
// into this app's own day-count (Activities.daysFromYMD()). Returns 0
// (Activities' own "not set" default - its own header comment) for
// anything missing or not parseable as at least yyyy-MM-dd, rather than
// guessing or throwing - an importer that aborts the whole file over one
// bad date is worse than one that leaves that single field unset.
int p6xmlParseDateToDays (String raw) {
  if (raw == null || raw.length() < 10) return 0;
  try {
    int year = Integer.parseInt(raw.substring(0, 4));
    int month = Integer.parseInt(raw.substring(5, 7));
    int day = Integer.parseInt(raw.substring(8, 10));
    return allActivities.daysFromYMD(year, month, day);
  }
  catch (Exception e) {
    return 0;
  }
}

// See this file's own header "LAG UNITS" comment - applies the one
// explicit, documented 8-hour-day assumption. A raw value of "" (no Lag
// element at all - a plain Finish-to-Start with no lag is the common
// case) reads back as 0 days, same as a native Link's own default
// (links.pde).
float p6xmlLagDays (String raw) {
  if (raw == null || raw.length() == 0) return 0;
  try {
    return Float.parseFloat(raw) / 8.0;
  }
  catch (Exception e) {
    return 0;
  }
}

// Classifies a Relationship's own Type field text into this app's own
// FS/SS/FF/SF vocabulary (links.pde's own comment - the IfcRelSequence
// vocabulary). Tolerant of both PMXML flavors actually seen in the
// wild - a short code ("PR_FS", "FS") and a spelled-out EPPM-style
// string ("Finish to Start") - by checking for either form, uppercased.
// Checked most-specific-first (Start-to-Finish and Finish-to-Finish
// before the bare "FS"/"SS" substrings they could otherwise be confused
// with) so a spelled-out string can never fall through to the wrong
// 2-letter code. Defaults to "FS", P6's own overwhelmingly common
// default relationship type, for anything unrecognized rather than
// leaving the field blank.
String p6xmlRelationshipType (String raw) {
  String t = (raw == null) ? "" : raw.toUpperCase();
  if (t.contains("START TO FINISH") || t.endsWith("_SF") || t.equals("SF")) return "SF";
  if (t.contains("FINISH TO FINISH") || t.endsWith("_FF") || t.equals("FF")) return "FF";
  if (t.contains("START TO START") || t.endsWith("_SS") || t.equals("SS")) return "SS";
  return "FS"; // covers "FINISH TO START"/"_FS"/"FS" and the unrecognized-default case alike
}

// Plain counts a caller (console command/menu action) reports back to
// the person - this importer never pops its own dialog/summary, same
// division of responsibility as import_objects_GEOJSON() and friends
// (whose own caller - fileSelected.pde - does the println()/UI
// reporting, not the importer itself).
class P6XmlImportResult {
  int wbsImported;
  int activitiesImported;
  int linksImported;
  int linksSkipped; // predecessor and/or successor ObjectId not found in this file
}

// Reads Filename as a PMXML file and creates WbsNodes/Activities/Links
// records from it. The whole import is one Schedule-history undo step
// (beginScheduleChange()/endScheduleChange() wraps all three passes
// below), the same "one undo per user-visible action" convention
// syncAllPhaseRatiosFromActivities() (scheduleShading.pde)/
// autoPhaseRatioFaces_Selection() (modify3D.pde) already follow for
// their own multi-record writes.
//
// Appends to whatever WbsNodes/Activities/Links already exist, rather
// than clearing them first - consistent with every other importer in
// this app (import_objects_GEOJSON() and the rest all ADD to the
// existing scene, never replace it); re-running this on the same file
// twice will therefore create duplicate WBS/Activities, same as
// importing the same GeoJSON file twice creates duplicate geometry.
P6XmlImportResult import_schedule_P6XML (String Filename) {
  P6XmlImportResult result = new P6XmlImportResult();

  // loadXML() only returns null for some failure shapes (file missing/
  // truly unreadable); content that exists and is readable but isn't
  // well-formed XML (a truncated file, a non-XML file with an XML-ish
  // extension, ...) makes the underlying parser (PApplet.loadXML() ->
  // XML's own constructor -> Xerces) throw instead - a RuntimeException
  // wrapping a SAXParseException, not a null return. Both failure
  // shapes mean the same thing to this importer - "nothing usable in
  // this file" - so both get the same 0-counts result a caller would
  // also get from a genuinely empty file, rather than this import
  // crashing the whole command/menu action that triggered it over a
  // file that merely isn't valid XML.
  XML root = null;
  try {
    root = loadXML(Filename);
  } catch (Exception e) {
    return result;
  }
  if (root == null) return result; // unreadable/not XML at all - 0 counts, same as a caller would get from an empty file

  ArrayList<XML> wbsElements = new ArrayList<XML>();
  p6xmlCollectAll(root, "WBS", wbsElements);
  ArrayList<XML> activityElements = new ArrayList<XML>();
  p6xmlCollectAll(root, "Activity", activityElements);
  ArrayList<XML> relationshipElements = new ArrayList<XML>();
  p6xmlCollectAll(root, "Relationship", relationshipElements);

  beginScheduleChange();

  // Pass 1 - WBS nodes, parent-less at first (a ParentObjectId can point
  // to a WBS this loop hasn't reached yet, so parent resolution is a
  // deliberate second pass over the same map, below - exactly the
  // "collect everything, resolve references afterward" shape
  // Activities.findByPersistentId()/scheduleLinking.pde's own
  // targetsLinkedToActivity() already use for the same reason).
  java.util.HashMap<String, Integer> wbsByObjectId = new java.util.HashMap<String, Integer>();
  java.util.HashMap<String, String> wbsParentObjectIdByObjectId = new java.util.HashMap<String, String>();
  for (XML wbsEl : wbsElements) {
    String objectId = p6xmlChildText(wbsEl, "ObjectId", "");
    if (objectId.length() == 0 || wbsByObjectId.containsKey(objectId)) continue; // no id, or a duplicate - can't be referenced reliably, skip
    String code = p6xmlChildText(wbsEl, "Code", "");
    String name = p6xmlChildText(wbsEl, "Name", code); // some exports only ever set Code, not Name
    int ourIndex = allWbsNodes.create(code, name, -1);
    wbsByObjectId.put(objectId, ourIndex);
    String parentObjectId = p6xmlChildText(wbsEl, "ParentObjectId", "");
    if (parentObjectId.length() > 0) wbsParentObjectIdByObjectId.put(objectId, parentObjectId);
    result.wbsImported++;
  }
  for (java.util.Map.Entry<String, String> entry : wbsParentObjectIdByObjectId.entrySet()) {
    Integer ourIndex = wbsByObjectId.get(entry.getKey());
    Integer parentIndex = wbsByObjectId.get(entry.getValue());
    if (ourIndex != null && parentIndex != null) {
      allWbsNodes.setParentIndex(ourIndex, parentIndex);
    }
    // parentIndex not found (e.g. the parent WBS belongs to a different
    // project not present in this file) - left at -1 (root), same
    // fallback WbsNodes.create() itself already defaults to.
  }

  // Pass 2 - Activities. Name candidates checked in order: PMXML
  // typically carries both a human Name and a short activity Id/code -
  // Name is strongly preferred, falling back to Id only when a file has
  // no Name at all, rather than ever leaving an Activity entirely
  // unnamed.
  String[] NAME_FIELDS = { "Name", "Id" };
  String[] START_FIELDS = { "PlannedStartDate", "StartDate", "EarlyStartDate" };
  String[] FINISH_FIELDS = { "PlannedFinishDate", "FinishDate", "EarlyFinishDate" };
  java.util.HashMap<String, Integer> activityByObjectId = new java.util.HashMap<String, Integer>();
  for (XML activityEl : activityElements) {
    String objectId = p6xmlChildText(activityEl, "ObjectId", "");
    if (objectId.length() == 0 || activityByObjectId.containsKey(objectId)) continue;

    String name = p6xmlChildTextAny(activityEl, NAME_FIELDS, "Untitled Activity");
    String wbsObjectId = p6xmlChildText(activityEl, "WBSObjectId", "");
    Integer wbsIndex = wbsByObjectId.get(wbsObjectId);
    int ourIndex = allActivities.create(name, (wbsIndex == null) ? -1 : wbsIndex);

    allActivities.setStatus(ourIndex, p6xmlChildText(activityEl, "Status", ""));
    allActivities.setScheduleStart(ourIndex, p6xmlParseDateToDays(p6xmlChildTextAny(activityEl, START_FIELDS, "")));
    allActivities.setScheduleFinish(ourIndex, p6xmlParseDateToDays(p6xmlChildTextAny(activityEl, FINISH_FIELDS, "")));
    allActivities.setActualStart(ourIndex, p6xmlParseDateToDays(p6xmlChildText(activityEl, "ActualStartDate", "")));
    allActivities.setActualFinish(ourIndex, p6xmlParseDateToDays(p6xmlChildText(activityEl, "ActualFinishDate", "")));
    // PercentComplete is 0..100 in PMXML; Activities.completion is 0..1
    // (activities.pde's own setCompletion() clamps regardless).
    allActivities.setCompletion(ourIndex, p6xmlChildFloat(activityEl, "PercentComplete", 0) / 100.0);

    activityByObjectId.put(objectId, ourIndex);
    result.activitiesImported++;
  }

  // Pass 3 - Relationships -> Links. Both ends must resolve to an
  // Activity imported in THIS SAME pass (cross-project relationships,
  // or a predecessor/successor this file never defines, have nothing to
  // point at here) - counted, not silently dropped, so
  // P6XmlImportResult's own linksSkipped tells the person importing
  // that some relationships didn't make it across, same spirit as
  // geojsonNoteSkipped()'s own running counter.
  for (XML relEl : relationshipElements) {
    String predecessorObjectId = p6xmlChildText(relEl, "PredecessorActivityObjectId", "");
    String successorObjectId = p6xmlChildText(relEl, "SuccessorActivityObjectId", "");
    Integer fromIndex = activityByObjectId.get(predecessorObjectId);
    Integer toIndex = activityByObjectId.get(successorObjectId);
    if (fromIndex == null || toIndex == null) {
      result.linksSkipped++;
      continue;
    }
    String type = p6xmlRelationshipType(p6xmlChildText(relEl, "Type", ""));
    float lagDays = p6xmlLagDays(p6xmlChildText(relEl, "Lag", ""));
    allLinks.create(fromIndex, toIndex, type, lagDays);
    result.linksImported++;
  }

  endScheduleChange();
  UI_rollout.revise();

  return result;
}

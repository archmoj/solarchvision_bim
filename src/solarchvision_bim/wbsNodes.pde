// WbsNodes: the Work Breakdown Structure tree - purely organizational,
// no dates/completion of its own (those live on Activities, which
// reference a WbsNode by index - see activities.pde). Same shape as
// P6's own split (discussed at length before this file was written):
// WBS is a hierarchical catalog, Activities are a flat collection that
// each carry a reference back into it.
//
// Flat array + parentIndex, not nested XML - a tree via parent
// pointers, same idiom Faces/Polylines already use for their own
// vertex connectivity (an index into a shared, flat pool), just one
// level of indirection narrower (a node points at its own parent,
// singular, rather than a variable-length list of children). This
// class and Activities/Links (activities.pde/links.pde) all live
// together in ONE Schedule undo-history snapshot (undoRedoSchedule.pde)
// - exactly why index-based references between them are safe: see that
// file's own header comment for the Points/Faces precedent this
// mirrors.
//
// Deliberately NOT given the tombstone/manual-purge treatment
// Activities has (activities.pde's own header comment on why). Nothing
// outside the Schedule history can reference a WbsNode (only Activities
// do, and they're in the same snapshot), so there's no cross-history
// staleness risk here to guard against. Delete/reparent support isn't
// built yet - this first pass is create/read only; see this class's own
// header note wherever it's extended.
class WbsNodes {

  final static String CLASS_STAMP = "wbsNode";

  WbsNodes () { // constructor
    makeEmpty(0);
  }

  int num;

  String[] code; // display code, e.g. "1.2.3" - purely a label, not used for any lookup
  String[] name;
  int[] parentIndex; // -1 = root (no parent)

  // Opaque, caller-defined JSON metadata, one entry per node - same
  // convention as every other class's own extraParams (groups.pde's own
  // comment on this field applies here verbatim).
  String[] extraParams;

  void makeEmpty (int n) {
    beginScheduleChange();

    this.num = n;
    this.code = new String[n];
    this.name = new String[n];
    this.parentIndex = new int[n];
    java.util.Arrays.fill(this.code, "");
    java.util.Arrays.fill(this.name, "");
    java.util.Arrays.fill(this.parentIndex, -1);
    this.extraParams = new String[n];
    java.util.Arrays.fill(this.extraParams, "");

    endScheduleChange();
  }

  int create (String code, String name, int parentIndex) {
    beginScheduleChange();

    this.code = (String[]) append(this.code, code);
    this.name = (String[]) append(this.name, name);
    this.parentIndex = append(this.parentIndex, parentIndex);
    this.extraParams = (String[]) append(this.extraParams, "");
    this.num += 1;

    endScheduleChange();
    return this.num - 1;
  }

  String getCode (int n) { return this.code[n]; }
  String getName (int n) { return this.name[n]; }
  int getParentIndex (int n) { return this.parentIndex[n]; }

  void setCode (int n, String v) { this.code[n] = v; }
  void setName (int n, String v) { this.name[n] = v; }
  void setParentIndex (int n, int v) { this.parentIndex[n] = v; }

  // Defensive the same way Groups.getExtraParams() is - never throws,
  // just reads as "no extra params" past the end.
  String getExtraParams (int n) {
    if (this.extraParams == null || n < 0 || n >= this.extraParams.length) return "";
    return this.extraParams[n];
  }

  void setExtraParams (int n, String json) {
    this.extraParams[n] = json;
  }

  JSONObject getExtraParamsObject (int n) {
    return extraParamsToJSONObject(this.getExtraParams(n));
  }

  void setExtraParamsObject (int n, JSONObject obj) {
    this.setExtraParams(n, extraParamsFromJSONObject(obj));
  }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setString(child, "code", this.code[i]);
      XML_setString(child, "name", this.name[i]);
      XML_setInt(child, "parentIndex", this.parentIndex[i]);
      XML_setString(child, "extraParams", this.getExtraParams(i));
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      this.code[i] = XML_getString(children[i], "code", "");
      this.name[i] = XML_getString(children[i], "name", "");
      this.parentIndex[i] = XML_getInt(children[i], "parentIndex", -1);
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
    }
  }
}

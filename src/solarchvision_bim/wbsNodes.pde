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

  // Reparent - just a setParentIndex() with a cycle guard, since (unlike
  // every other field here) a bad parentIndex value can make
  // scheduleExplorer.pde's own tree-walk loop forever without its
  // defensive visiting/everShown guards ever kicking in for well-formed
  // data. Walks up from the proposed new parent; if n itself is on that
  // chain, the move would make n its own ancestor, so it's refused
  // (returns false) and parentIndex is left unchanged. newParentIndex ==
  // n (a node parenting itself directly) is refused the same way, since
  // the walk below starts at newParentIndex itself.
  boolean reparent (int n, int newParentIndex) {
    if (n < 0 || n >= this.num) return false;
    if (newParentIndex != -1) {
      int walk = newParentIndex;
      int guard = 0;
      while (walk != -1) {
        if (walk == n) return false; // would create a cycle
        if (walk < 0 || walk >= this.num) break; // dangling - not this method's problem to fix
        walk = this.parentIndex[walk];
        guard++;
        if (guard > this.num) break; // already-cyclic data elsewhere - don't hang on it either
      }
    }

    beginScheduleChange();
    this.parentIndex[n] = newParentIndex;
    endScheduleChange();
    return true;
  }

  // General-purpose single-node removal - this class's own header
  // comment named this ("Delete/reparent support isn't built yet")
  // as the one piece deliberately left out of the first pass; this is
  // that piece. Unlike Links.removeAt() (links.pde, same step), a
  // WbsNode IS referenced by index from two places - other WbsNodes'
  // own parentIndex, and Activities' own wbsNodeIndex (activities.pde)
  // - so removing one can't just compact and walk away; every such
  // reference needs remapping too, same shape as
  // Activities.purgeDeleted()'s own oldToNew[] remap
  // (activities.pde/links.pde's own reindexActivities()).
  //
  // Deleting a WBS folder node is expected to keep what was under it
  // rather than cascading the delete downward - so both this node's own
  // child WbsNodes and any Activity directly assigned to it are
  // promoted to sit under n's own former parent (same place n itself
  // used to sit), not orphaned to root and not deleted themselves.
  void removeAt (int n) {
    if (n < 0 || n >= this.num) return;

    beginScheduleChange();

    int promotedParent = this.parentIndex[n]; // n's own former parent - where its children/Activities move to

    int survivingCount = this.num - 1;
    int[] oldToNew = new int[this.num];
    int w = 0;
    for (int i = 0; i < this.num; i++) {
      oldToNew[i] = (i == n) ? -1 : w++;
    }
    int newPromotedParent = (promotedParent == -1 || promotedParent == n) ? -1
      : (promotedParent >= 0 && promotedParent < oldToNew.length ? oldToNew[promotedParent] : -1);

    String[] newCode = new String[survivingCount];
    String[] newName = new String[survivingCount];
    int[] newParentIndex = new int[survivingCount];
    String[] newExtraParams = new String[survivingCount];

    w = 0;
    for (int i = 0; i < this.num; i++) {
      if (i == n) continue;
      newCode[w] = this.code[i];
      newName[w] = this.name[i];
      newExtraParams[w] = this.extraParams[i];
      if (this.parentIndex[i] == n) {
        newParentIndex[w] = newPromotedParent; // this node's children move up to n's own former parent
      } else if (this.parentIndex[i] >= 0 && this.parentIndex[i] < oldToNew.length) {
        newParentIndex[w] = oldToNew[this.parentIndex[i]];
      } else {
        newParentIndex[w] = -1; // already-dangling - leave it at root rather than guessing
      }
      w++;
    }

    this.num = survivingCount;
    this.code = newCode;
    this.name = newName;
    this.parentIndex = newParentIndex;
    this.extraParams = newExtraParams;

    // Activities directly assigned to n move up the same way its child
    // WbsNodes just did - done BEFORE endScheduleChange() returns below,
    // not after: buildScheduleSnapshot() (undoRedoSchedule.pde) captures
    // WbsNodes/Activities/Links together as one committed snapshot per
    // begin/endScheduleChange() pair, so an Activities write made after
    // this method's own endScheduleChange() had already closed the pair
    // would silently fall outside that snapshot - undoable-looking but
    // not actually undone/redone in lockstep with the WbsNodes change
    // that caused it. allActivities is this file's one cross-class
    // reference, same direct-global convention scheduleExplorer.pde/
    // scheduleShading.pde already use rather than threading Activities
    // through as a parameter (unlike links.pde's removeLinksTouchingActivity(),
    // which is called mid-purge, before purgeDeleted() has settled its
    // own arrays - no such ordering constraint applies here).
    for (int a = 0; a < allActivities.num; a++) {
      int wbsRef = allActivities.getWbsNodeIndex(a);
      if (wbsRef == n) {
        allActivities.setWbsNodeIndex(a, newPromotedParent);
      } else if (wbsRef > n) {
        allActivities.setWbsNodeIndex(a, wbsRef - 1); // oldToNew[wbsRef] without rebuilding it - every index above n shifts down by exactly one
      }
    }

    endScheduleChange();
  }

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

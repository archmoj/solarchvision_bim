// Links: the project network's own edges - a Relationship/dependency
// between two Activities (activities.pde), same "flat pool +
// index-array connectivity" idiom Faces/Polylines already use for their
// own vertex connectivity (faces.pde's/polylines.pde's own nodes[][]
// into allPoints) - see activities.pde's own header comment for why
// that idiom is safe here specifically (Links and Activities both live
// in the one shared Schedule undo-history snapshot, so an index from
// one into the other is always restored in lockstep with its target,
// the same guarantee Faces->Points already relies on).
//
// type follows IfcRelSequence's own SequenceType vocabulary (the
// standard CPM relationship kinds) rather than inventing a new one:
// "FS" (finish-to-start), "SS" (start-to-start), "FF" (finish-to-
// finish), "SF" (start-to-finish). lag is in days, same unit as
// Activities' own day-count fields (negative = lead, a head start
// rather than a delay).
//
// No tombstone of its own - nothing references a Link by index (unlike
// Activities, which Links themselves reference), so there's no
// cross-reference staleness this class needs to guard against; a Link
// can be removed outright. removeLinksTouchingActivity()/
// reindexActivities() below exist specifically to keep this class
// consistent whenever Activities.purgeDeleted() (activities.pde)
// compacts its own array - not general-purpose delete/edit yet (that
// arrives alongside the rollout UI work).
class Links {

  final static String CLASS_STAMP = "link";

  Links () { // constructor
    makeEmpty(0);
  }

  int num;

  int[] fromActivity; // index into allActivities (predecessor)
  int[] toActivity; // index into allActivities (successor)
  String[] type; // "FS"/"SS"/"FF"/"SF" - see this class's own header comment
  float[] lag; // days; negative = lead

  // Opaque, caller-defined JSON metadata, one entry per link - same
  // convention as every other class's own extraParams.
  String[] extraParams;

  void makeEmpty (int n) {
    beginScheduleChange();

    this.num = n;
    this.fromActivity = new int[n];
    this.toActivity = new int[n];
    this.type = new String[n];
    java.util.Arrays.fill(this.type, "FS");
    this.lag = new float[n];
    this.extraParams = new String[n];
    java.util.Arrays.fill(this.extraParams, "");

    endScheduleChange();
  }

  int create (int fromActivity, int toActivity, String type, float lag) {
    beginScheduleChange();

    this.fromActivity = append(this.fromActivity, fromActivity);
    this.toActivity = append(this.toActivity, toActivity);
    this.type = (String[]) append(this.type, type);
    this.lag = append(this.lag, lag);
    this.extraParams = (String[]) append(this.extraParams, "");
    this.num += 1;

    endScheduleChange();
    return this.num - 1;
  }

  int getFromActivity (int n) { return this.fromActivity[n]; }
  int getToActivity (int n) { return this.toActivity[n]; }
  String getType (int n) { return this.type[n]; }
  float getLag (int n) { return this.lag[n]; }

  void setFromActivity (int n, int v) { this.fromActivity[n] = v; }
  void setToActivity (int n, int v) { this.toActivity[n] = v; }
  void setType (int n, String v) { this.type[n] = v; }
  void setLag (int n, float v) { this.lag[n] = v; }

  // General-purpose single-link removal - the rollout UI's own "Remove"
  // affordance on a Link row. Unlike removeLinksTouchingActivity() above
  // (which drops every Link touching a given, already-tombstoned
  // Activity), this removes exactly one Link by its own index,
  // compacting the arrays by one slot. No index anywhere else in the
  // app references a Link by number (see this class's own header
  // comment), so there's no remap to propagate afterward - unlike
  // Activities.purgeDeleted()'s own reindexActivities() step.
  void removeAt (int n) {
    if (n < 0 || n >= this.num) return;

    beginScheduleChange();

    int survivingCount = this.num - 1;
    int[] newFromActivity = new int[survivingCount];
    int[] newToActivity = new int[survivingCount];
    String[] newType = new String[survivingCount];
    float[] newLag = new float[survivingCount];
    String[] newExtraParams = new String[survivingCount];

    int w = 0;
    for (int i = 0; i < this.num; i++) {
      if (i == n) continue;
      newFromActivity[w] = this.fromActivity[i];
      newToActivity[w] = this.toActivity[i];
      newType[w] = this.type[i];
      newLag[w] = this.lag[i];
      newExtraParams[w] = this.extraParams[i];
      w++;
    }

    this.num = survivingCount;
    this.fromActivity = newFromActivity;
    this.toActivity = newToActivity;
    this.type = newType;
    this.lag = newLag;
    this.extraParams = newExtraParams;

    endScheduleChange();
  }

  // Called only from Activities.purgeDeleted() (activities.pde), before
  // it compacts its own array - drops every Link whose fromActivity or
  // toActivity currently points at a tombstoned (not-yet-compacted)
  // Activity. Takes the Activities instance itself (not just an index
  // list) so it can call its still-full-length isDeleted() directly,
  // before any index has shifted.
  void removeLinksTouchingActivity (Activities activities) {
    beginScheduleChange();

    int survivingCount = 0;
    for (int i = 0; i < this.num; i++) {
      if (!activities.isDeleted(this.fromActivity[i]) && !activities.isDeleted(this.toActivity[i])) {
        survivingCount++;
      }
    }

    if (survivingCount < this.num) {
      int[] newFromActivity = new int[survivingCount];
      int[] newToActivity = new int[survivingCount];
      String[] newType = new String[survivingCount];
      float[] newLag = new float[survivingCount];
      String[] newExtraParams = new String[survivingCount];

      int w = 0;
      for (int i = 0; i < this.num; i++) {
        if (activities.isDeleted(this.fromActivity[i]) || activities.isDeleted(this.toActivity[i])) continue;
        newFromActivity[w] = this.fromActivity[i];
        newToActivity[w] = this.toActivity[i];
        newType[w] = this.type[i];
        newLag[w] = this.lag[i];
        newExtraParams[w] = this.extraParams[i];
        w++;
      }

      this.num = survivingCount;
      this.fromActivity = newFromActivity;
      this.toActivity = newToActivity;
      this.type = newType;
      this.lag = newLag;
      this.extraParams = newExtraParams;
    }

    endScheduleChange();
  }

  // Called only from Activities.purgeDeleted(), right after it has
  // built its own oldToNew[] remap and right before it adopts its newly
  // compacted arrays. By the time this runs, removeLinksTouchingActivity()
  // above has already dropped every Link that would otherwise resolve
  // to oldToNew[...] == -1, so every remaining fromActivity/toActivity
  // is expected to have a valid (>= 0) replacement - the defensive
  // skip below only guards against that invariant somehow not holding,
  // it isn't the normal path.
  void reindexActivities (int[] oldToNew) {
    beginScheduleChange();

    for (int i = 0; i < this.num; i++) {
      int newFrom = (this.fromActivity[i] >= 0 && this.fromActivity[i] < oldToNew.length) ? oldToNew[this.fromActivity[i]] : -1;
      int newTo = (this.toActivity[i] >= 0 && this.toActivity[i] < oldToNew.length) ? oldToNew[this.toActivity[i]] : -1;
      if (newFrom >= 0) this.fromActivity[i] = newFrom;
      if (newTo >= 0) this.toActivity[i] = newTo;
    }

    endScheduleChange();
  }

  JSONObject getExtraParamsObject (int n) {
    return extraParamsToJSONObject(this.getExtraParams(n));
  }

  void setExtraParamsObject (int n, JSONObject obj) {
    this.setExtraParams(n, extraParamsFromJSONObject(obj));
  }

  String getExtraParams (int n) {
    if (this.extraParams == null || n < 0 || n >= this.extraParams.length) return "";
    return this.extraParams[n];
  }

  void setExtraParams (int n, String json) {
    this.extraParams[n] = json;
  }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setInt(child, "fromActivity", this.fromActivity[i]);
      XML_setInt(child, "toActivity", this.toActivity[i]);
      XML_setString(child, "type", this.type[i]);
      XML_setFloat(child, "lag", this.lag[i]);
      XML_setString(child, "extraParams", this.getExtraParams(i));
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      this.fromActivity[i] = XML_getInt(children[i], "fromActivity", -1);
      this.toActivity[i] = XML_getInt(children[i], "toActivity", -1);
      this.type[i] = XML_getString(children[i], "type", "FS");
      this.lag[i] = XML_getFloat(children[i], "lag", 0);
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
    }
  }
}

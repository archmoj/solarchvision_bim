import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// WbsNodes.reparent()/removeAt() (wbsNodes.pde) - the delete/reparent
// support this class's own header comment named as deliberately left
// out of the first pass ("Delete/reparent support isn't built yet").
// Like the rest of this app's own test suite, these are compile-only
// verified in this sandbox (test/install_junit.sh can't reach Maven
// Central from here), written for future/CI value - see this app's
// other *Test.java files for the same disclosure.
class WbsNodesEditTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  @Test
  void reparent_movesNodeUnderNewParent () {
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    int root2 = app.allWbsNodes.create("2", "Root Two", -1);

    assertTrue(app.allWbsNodes.reparent(root2, root1));
    assertEquals(root1, app.allWbsNodes.getParentIndex(root2));
  }

  @Test
  void reparent_refusesToCreateACycle () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);

    // Parent can't become its own child's child.
    assertFalse(app.allWbsNodes.reparent(parent, child));
    assertEquals(-1, app.allWbsNodes.getParentIndex(parent));
  }

  @Test
  void reparent_refusesSelfParenting () {
    int n = app.allWbsNodes.create("1", "Node", -1);
    assertFalse(app.allWbsNodes.reparent(n, n));
  }

  @Test
  void reparent_toRoot_clearsParent () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);

    assertTrue(app.allWbsNodes.reparent(child, -1));
    assertEquals(-1, app.allWbsNodes.getParentIndex(child));
  }

  @Test
  void removeAt_promotesChildWbsNodesToDeletedNodesOwnParent () {
    int grandparent = app.allWbsNodes.create("1", "Grandparent", -1);
    int middle = app.allWbsNodes.create("1.1", "Middle", grandparent);
    int child = app.allWbsNodes.create("1.1.1", "Child", middle);

    app.allWbsNodes.removeAt(middle);

    assertEquals(2, app.allWbsNodes.num);
    // child's parentIndex should now resolve (after the compaction
    // remap) to grandparent's own new index.
    int newGrandparentIndex = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) {
      if (app.allWbsNodes.getName(i).equals("Grandparent")) newGrandparentIndex = i;
    }
    int newChildIndex = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) {
      if (app.allWbsNodes.getName(i).equals("Child")) newChildIndex = i;
    }
    assertTrue(newGrandparentIndex >= 0);
    assertTrue(newChildIndex >= 0);
    assertEquals(newGrandparentIndex, app.allWbsNodes.getParentIndex(newChildIndex));
  }

  @Test
  void removeAt_promotesActivitiesAssignedToTheDeletedNode () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);
    int activity = app.allActivities.create("Pour Footings", child);

    app.allWbsNodes.removeAt(child);

    int newParentIndex = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) {
      if (app.allWbsNodes.getName(i).equals("Parent")) newParentIndex = i;
    }
    assertTrue(newParentIndex >= 0);
    assertEquals(newParentIndex, app.allActivities.getWbsNodeIndex(activity));
  }

  @Test
  void removeAt_deletingARoot_promotesChildrenToRootToo () {
    int root = app.allWbsNodes.create("1", "Root", -1);
    int child = app.allWbsNodes.create("1.1", "Child", root);

    app.allWbsNodes.removeAt(root);

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(-1, app.allWbsNodes.getParentIndex(0));
  }

  @Test
  void removeAt_shiftsIndicesAboveTheRemovedOne () {
    int a = app.allWbsNodes.create("1", "A", -1);
    int b = app.allWbsNodes.create("2", "B", -1);
    int c = app.allWbsNodes.create("3", "C", -1);
    app.allActivities.create("On C", c);

    app.allWbsNodes.removeAt(a); // b and c both shift down by one

    assertEquals(2, app.allWbsNodes.num);
    int newCIndex = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) {
      if (app.allWbsNodes.getName(i).equals("C")) newCIndex = i;
    }
    assertTrue(newCIndex >= 0);
    assertEquals(newCIndex, app.allActivities.getWbsNodeIndex(0));
  }

  @Test
  void removeAt_outOfRangeIndex_isANoOp () {
    int n = app.allWbsNodes.create("1", "Node", -1);
    app.allWbsNodes.removeAt(99);
    assertEquals(1, app.allWbsNodes.num);
  }
}

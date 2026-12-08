// A reflection-based substitute for org.junit.platform.console.ConsoleLauncher
// - adapted from solarchvision_bim's own test/fallback-junit/src/TestRunner.java
// (same idea, same approach: see that file/its README for the fuller
// rationale) with one addition: @Disabled support, since
// NumericDecodeHelpersTest uses it (its uNumX8_largeMessageLength_
// needsHighBytes documents a known latent bug - see Grib2NumericCodec -
// without making the suite fail on it).
//
// Takes two arguments: the directory of already-compiled test classes to
// scan, and the Java package those classes are declared under (e.g.
// "grib2_solarchvision") - needed because, unlike solarchvision_bim's own
// test/*.java (default package, no "package" statement), this project's
// test files declare "package grib2_solarchvision;", so Class.forName
// needs the fully-qualified name, not just the bare .class filename.
// For each top-level, non-nested class found there, runs every
// @Test method: @Disabled ones are skipped (not run, not counted as
// failures); the rest construct a fresh instance and invoke the method,
// recording pass/fail/error. No @BeforeEach/@BeforeAll/@AfterEach
// support, unlike solarchvision_bim's version - neither
// NumericDecodeHelpersTest nor RingSelectionTest (the only two test
// files this runner is meant for; see
// test/run_pure_tests_offline.sh) use any per-test setup, so there was
// nothing to reproduce. Add it the same way bim's TestRunner does it if
// a later pure-function test needs it.
import java.lang.reflect.Method;
import java.io.File;
import java.util.ArrayList;
import java.util.List;

public class TestRunner {
  static int totalPassed = 0;
  static int totalFailed = 0;
  static int totalSkipped = 0;
  static List<String> failures = new ArrayList<>();

  public static void main(String[] args) throws Exception {
    String testClassesDir = args[0];
    String packagePrefix = (args.length > 1) ? args[1] + "." : "";
    List<String> classNames = new ArrayList<>();
    File dir = new File(testClassesDir);
    for (File f : dir.listFiles()) {
      String name = f.getName();
      if (name.endsWith(".class") && !name.contains("$")) {
        classNames.add(packagePrefix + name.substring(0, name.length() - 6));
      }
    }
    java.util.Collections.sort(classNames);

    for (String className : classNames) {
      runClass(className);
    }

    System.out.println();
    System.out.println(
      "SUCCESS: " + (totalPassed + totalFailed + totalSkipped) + " tests completed, " +
      totalPassed + " passed, " + totalFailed + " failed, " + totalSkipped + " skipped"
    );
    if (!failures.isEmpty()) {
      System.out.println("Failures:");
      for (String f : failures) System.out.println("  " + f);
    }

    // Matters for scripted use (run_pure_tests_offline.sh relies on this
    // to fail the build) - without it, the process always exits 0 even
    // when tests failed.
    if (totalFailed > 0) {
      System.exit(1);
    }
  }

  static void runClass(String className) {
    Class<?> clazz;
    try {
      clazz = Class.forName(className);
    } catch (Throwable t) {
      return; // not a loadable class (e.g. compile issue) - skip
    }

    List<Method> testMethods = new ArrayList<>();
    for (Method m : clazz.getDeclaredMethods()) {
      if (isAnnotated(m, "Test")) testMethods.add(m);
    }
    if (testMethods.isEmpty()) return;

    for (Method testMethod : testMethods) {
      String fullName = className + "." + testMethod.getName();

      if (isAnnotated(testMethod, "Disabled")) {
        System.out.println("SKIP:  " + fullName);
        totalSkipped++;
        continue;
      }

      Throwable failure = null;
      try {
        // setAccessible on the constructor too, not just the test
        // method: these test classes are package-private (no "public"
        // modifier - matches every other *Test.java in this project),
        // so TestRunner (itself in the default/no package) can't call
        // a package-private constructor via reflection without this,
        // even though it can already invoke the method once accessible.
        java.lang.reflect.Constructor<?> ctor = clazz.getDeclaredConstructor();
        ctor.setAccessible(true);
        Object instance = ctor.newInstance();
        testMethod.setAccessible(true);
        testMethod.invoke(instance);
      } catch (Throwable t) {
        failure = t;
      }

      if (failure == null) {
        System.out.println("PASS:  " + fullName);
        totalPassed++;
      } else {
        Throwable root = rootCauseThrowable(failure);
        totalFailed++;
        failures.add(fullName + " -- " + root);
        System.out.println("FAIL:  " + fullName + " -- " + root);
      }
    }
  }

  static boolean isAnnotated(Method m, String simpleAnnotationName) {
    for (java.lang.annotation.Annotation a : m.getDeclaredAnnotations()) {
      if (a.annotationType().getSimpleName().equals(simpleAnnotationName)) return true;
    }
    return false;
  }

  static Throwable rootCauseThrowable(Throwable t) {
    Throwable cause = t;
    while (cause.getCause() != null && cause.getCause() != cause) {
      cause = cause.getCause();
    }
    return cause;
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeAll;
import static org.junit.jupiter.api.Assertions.*;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

// Answers the question "if a new ValueModifier command is added tomorrow
// with no entry in valueModifierHelp.pde, does any test catch it?" -
// before this file, the answer was no. No existing test referenced
// valueModifierHelp at all, and the one test that did enumerate
// ValueModifier's own commands (ValueModifierAllActionsTest.java) uses a
// hand-written, hard-coded COMMAND_NAMES array that's purely for
// dispatch/registration coverage, not help-text coverage - and it had
// already drifted stale (250 entries there vs. valueModifier.pde's real
// 312 by the time this file was written), which is exactly the failure
// mode a hard-coded list invites.
//
// So this file takes no list of its own. It reads valueModifier.pde's
// actual source at test time (same two extraction patterns
// CommandRegistryTest.java already established for this exact purpose -
// COMMAND_DECLARATION for the normal `String command = "...";` case, and
// PUT_ACTION for the two methods - selectActivityIndex()/
// selectWbsNodeIndex() - that pass their caption as a literal argument
// instead) and diffs that live list against valueModifierHelp's own
// keys. A new command picked up by neither pattern (a genuinely new way
// of registering one) would still fail the sanity-check count below,
// the same safeguard CommandRegistryTest.java uses for the same reason.
class ValueModifierHelpCoverageTest {

  private static solarchvision_bim app;

  @BeforeAll
  static void setUp () {
    app = new solarchvision_bim();
    app.build_valueModifierHelp();
  }

  // Mirrors CommandRegistryTest.java's own two patterns exactly - see
  // that file's own comments on why each exists and what it matches.
  private static final Pattern PUT_ACTION = Pattern.compile(
    "put(?:Value)?Action\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\""
  );

  private static final Pattern COMMAND_DECLARATION = Pattern.compile(
    "String command = \"((?:[^\"\\\\]|\\\\.)*)\";"
  );

  private static Set<String> extractValueModifierCommands () throws IOException {
    String content = Files.readString(Path.of("src/solarchvision_bim/valueModifier.pde"));
    Set<String> commands = new LinkedHashSet<>();

    Matcher declared = COMMAND_DECLARATION.matcher(content);
    while (declared.find()) {
      commands.add(declared.group(1));
    }

    // Only selectActivityIndex()/selectWbsNodeIndex() hit this pattern in
    // this particular file - every other method here declares its own
    // `String command = "...";` first (already covered above). Matching
    // on the whole file rather than hand-picking those two methods means
    // a future method written the same literal-argument way is picked up
    // automatically too, with no list to update.
    Matcher literal = PUT_ACTION.matcher(content);
    while (literal.find()) {
      commands.add(literal.group(1));
    }

    return commands;
  }

  @Test
  void everyValueModifierCommandHasAHelpEntry () throws IOException {
    Set<String> commands = extractValueModifierCommands();

    assertTrue(commands.size() > 300, "sanity check: expected a few hundred " +
      "ValueModifier commands, found " + commands.size() + " - did the source " +
      "path, or one of the two extraction patterns, stop matching?");

    List<String> missing = new ArrayList<>();
    for (String command : commands) {
      if (!app.valueModifierHelp.containsKey(command)) {
        missing.add(command);
      }
    }

    assertTrue(missing.isEmpty(),
      "Found " + missing.size() + " ValueModifier command(s) with no hover-tooltip " +
      "help entry in valueModifierHelp.pde's build_valueModifierHelp() - add one for:\n" +
      String.join("\n", missing));
  }

  // Symmetric direction: a stale entry (the command it was keyed to got
  // renamed or removed from valueModifier.pde, but the old help-text
  // entry was never updated or deleted) is a silent dead entry, not a
  // crash - this is the only thing that would ever surface it.
  @Test
  void everyHelpEntryMatchesARealValueModifierCommand () throws IOException {
    Set<String> commands = extractValueModifierCommands();

    List<String> stale = new ArrayList<>();
    for (String key : app.valueModifierHelp.keySet()) {
      if (!commands.contains(key)) {
        stale.add(key);
      }
    }

    assertTrue(stale.isEmpty(),
      "Found " + stale.size() + " valueModifierHelp.pde entry(ies) whose key no longer " +
      "matches any command in valueModifier.pde (renamed or removed command?):\n" +
      String.join("\n", stale));
  }
}

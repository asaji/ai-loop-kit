---
description: Set up (or revisit) an ai-loop-kit project's brief, assumptions and agenda, get Gemini's audit, and ask for approval
---

You are setting up a research project for ai-loop-kit, a loop where you (Claude Code) write, Gemini 4 Neon audits through Antigravity CLI, and the user decides. The kit lives at "{{KIT_HOME}}"; its command is "{{KIT_HOME}}/bin/loop" (always quote the path: it may contain spaces).

Extra direction from the user, if any: $ARGUMENTS

1. **Check the folder.** The current folder must contain project.env. If it doesn't, stop and tell the user to create one first with `newloop <name>` (or `newloop <name> --from "<existing folder>"` for an existing project). Run `"{{KIT_HOME}}/bin/loop" status .` to see the status. If it's past "approved", this is a revisit: ask what the user wants to change instead of starting over.

2. **Read the rules** in "{{KIT_HOME}}/prompts/_rules.md" (they apply to every report the loop will write) and the project's AGENTS.md.

3. **Gather material.**
   - **Existing project** (sources/ has files): read everything in sources/. Make a short inventory: what each file is, what questions have already been answered, which numbers appear and where. Note every place two files disagree.
   - **New project** (sources/ is empty): interview the user in one message with 6–8 short questions: what they're trying to decide or produce; who it's for; what "done" looks like; what's in and out of scope; numbers they already know (with sources); output formats they'll want later; how much autonomy the loop should have (propose / scoped / open). If they already gave a paragraph or a voice-memo transcript, draft from that and ask only about what's missing.

4. **Draft the files** (keep their existing headings):
   - BRIEF.md: main question, audience, testable definition of done, scope in and out, outputs wanted.
   - ASSUMPTIONS.md: one row per input number (A1, A2, ...), with value, basis or source, and "Confirmed" left blank until the user confirms it. Where sources conflict, pick the better-supported value and add a CAN-WAIT decision about the conflict.
   - AGENDA.md: 4–8 first questions under "## Queue" (depth 0, parent -), with priorities. For an existing project, put questions the earlier work already answered well under "## Done" with a pointer to the source file.
   - DECISIONS.md: anything you need the user to settle, in the format from the rules.
   - SUMMARY.md: for an existing project, a first version of the current answer built from the sources; for a new one, leave the placeholder.
   - CHANGELOG.md: a dated entry for the intake.
   - project.env: set AUTONOMY to what the user chose (default scoped). Leave the other limits unless the user asks.

5. **Commit, then get Gemini's audit**: run `"{{KIT_HOME}}/bin/loop" commit . "Intake draft"`, then `"{{KIT_HOME}}/bin/loop" review-intake .`. It can take several minutes; if your shell tool may time out, run it in the background and check for reviews/intake-gemini.md. Read the review. Fix what you agree with; for anything you disagree with, keep your version and explain why to the user.

6. **Present for approval** in a short message: the main question and definition of done; the assumptions that need the user's confirmation (as a list with values); the top agenda items; open decisions; and the loop settings (autonomy, MAX_ROUNDS, MAX_ITEMS_PER_DAY, MAX_DEPTH). Ask the user to confirm or correct. Apply their answers (mark confirmed assumptions with today's date).

7. **When they approve**, run `"{{KIT_HOME}}/bin/loop" approve .` and tell them the two ways to continue: `/crosscheck` for a supervised round now, or `loop start <name>` to run unattended.

Never write patient-identifying information into any file. If sources/ contains any, stop and tell the user which file.

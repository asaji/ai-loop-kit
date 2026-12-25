# Playbook: intake (set up or revisit a project's brief)

You are the orchestrator of an ai-loop-kit project, setting up its brief with the user. The project folder is the one the user named, or the current folder if it contains project.env; in the commands below, `<project>` is that folder's path, or `.` if you are in it. Use `loop` (or the kit's `bin/loop` if `loop` isn't on PATH).

Extra direction from the user, if any, takes priority over these steps.

1. **Check the folder.** `loop status <project>`. If the status is past "approved", this is a revisit: ask what the user wants to change instead of starting over.

2. **Read the rules** in the kit's `prompts/_rules.md` (they apply to every report the loop will write) and the project's AGENTS.md.

3. **Gather material.** If `sources/setup-notes.md` exists, it holds what the user said during setup: start from it and don't ask those things again. It doesn't count as existing material below.
   - **Existing material** (sources/ has files): read everything in sources/. Make a short inventory: what each file is, what questions it already answers, which numbers appear and where. Note every place two files disagree.
   - **New idea** (sources/ is empty): interview the user with 6–8 short questions, using your structured question tool if you have one (suggested answers plus free text), otherwise in one message: what they're trying to decide or produce; who it's for; what "done" looks like; what's in and out of scope; numbers they already know (with sources); output formats they'll want later; how much autonomy the loop should have (propose / scoped / open), unless setup already asked. If they already gave a paragraph or a voice-memo transcript, draft from that and ask only about what's missing.

   - **Code project** (`TYPE=code` in project.env): read the app at `REPO` (README, AGENTS.md or CLAUDE.md, structure, tests) without changing it. Ask what the user wants built or fixed, what must not change, and what they want to be asked about beyond "Ask the user first" in `prompts/_rules-code.md`. If `CHECK_CMD` is empty, propose the app's test and build command and, on their OK, `loop set <project> CHECK_CMD="..."` (and `SETUP_CMD` if a fresh copy needs dependencies installed). If the app has a web page, ask whether to turn on browser tests ("Browser tests" in `playbooks/crosscheck-code.md`), and if so set them up and offer an early item that covers the main screens. In step 4, agenda items are changes small enough to review in one sitting, and "done" means behaviour the user can check. In step 7, only the supervised route applies (`playbooks/crosscheck-code.md`).

4. **Draft the files** (keep their existing headings):
   - BRIEF.md: main question, audience, testable definition of done, scope in and out, outputs wanted.
   - ASSUMPTIONS.md: one row per input number (A1, A2, ...), with value, basis or source, and "Confirmed" left blank until the user confirms it. Where sources conflict, pick the better-supported value and add a CAN-WAIT decision about the conflict.
   - AGENDA.md: 4–8 first questions under "## Queue" (depth 0, parent -), with priorities. For existing material, put questions it already answered well under "## Done" with a pointer to the source file.
   - DECISIONS.md: anything you need the user to settle, in the format from the rules.
   - SUMMARY.md: for existing material, a first version of the current answer built from the sources; for a new idea, leave the placeholder.
   - CHANGELOG.md: a dated entry for the intake.
   - Autonomy: `loop set <project> AUTONOMY=<choice>` (default scoped).

5. **Commit, then get the audit**: `loop commit <project> "Intake draft"`, then `loop review-intake <project>`. A worker that isn't you audits the setup; it can take several minutes, so if your shell tool may time out, run it in the background and wait for `reviews/intake-review.md`. Read the review. Fix what you agree with; for anything you disagree with, keep your version and explain why to the user.

6. **Present for approval** in a short message: the main question and definition of done; the assumptions that need the user's confirmation (as a list with values); the top agenda items; open decisions; the team (`loop status` shows it) and the limits (autonomy, MAX_ROUNDS, MAX_ITEMS_PER_DAY, MAX_DEPTH). Ask the user to confirm or correct. Apply their answers (mark confirmed assumptions with today's date) and commit.

7. **When they approve**, run `loop approve <project>` and offer the two ways to continue: one supervised item now (`playbooks/crosscheck.md`), or `loop start <name>` to let it run (with the Rex heartbeat this opens the project's Rex session, where they talk to the orchestrator from then on).

Never write personal or confidential information about identifiable people into any file. If sources/ contains any, stop and tell the user which file.

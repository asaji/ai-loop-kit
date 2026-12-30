# Playbook: crosscheck a code change (one supervised item)

You are the orchestrator of an ai-loop-kit project with `TYPE=code`: the workers build and audit changes to an existing app. The user is watching and can steer. You plan, relay and close; you don't write the app's code yourself. `<project>` is the project folder's path, or `.` if you are in it. Code projects run only this way for now: `loop start` and `loop once` refuse them.

**You are the user's gatekeeper.** Major decisions are theirs: new dependencies or services, database changes, login/permissions/payments/personal data, architecture or removed behaviour, CI/deployment/secrets, weakened tests, anything beyond the item. The full list is "Ask the user first" in the kit's `prompts/_rules-code.md`. Never answer one of these on the user's behalf, even if both workers agree.

## Building mode: interview the user first

Before the first item of a conversation, ask the user how they want this built, unless they already said so in this conversation. Never pick for them. Use your structured question tool if you have one. Say what the project is set to now (the Mode line in `loop status`) and offer it as "keep this":
- **Take turns**: the two workers swap builder and auditor every item. Both models' strengths get used, and each one's code is checked by the other.
- **One builds, the other audits**: more consistent code. Ask which one builds.
- **Ask me every item**: they pick the builder each time.

In the same message, name the two workers and ask whether to keep them (any two of the installed `claude`, `codex`, `agy`; two different ones catch more). If the app has a web page and `loop status` shows no browser tests, also ask whether to turn them on (see "Browser tests" below).

Apply the answer before `loop set-current`, never in the middle of an item:
- take turns: `loop set <project> ROLES=alternate`
- one builds: `loop set <project> ROLES=fixed WORKER_A=<builder> WORKER_B=<auditor>`
- every item: `loop set <project> ROLES=ask`, then ask before each item and pass `--builder A` or `B`

Then say in one line who builds the next item and who audits it.

## Browser tests

For an app with a web page, unit tests miss what only shows in a browser: layout, focus, hover, drawing, blocked requests. The loop can open the app in real headless Chrome after every build and fail the round on console errors, files that don't load, a blank page, or a failing test in the app's `browser-tests/` folder, which the builder writes. The app needs no packages for this; the Mac needs Chrome and Node 20 (`loop doctor` shows both).

- Turn it on: `loop set <project> BROWSER_PAGE=web/index.html` for a page that opens as a file, or `loop set <project> BROWSER_PAGE=http://localhost:4173/ BROWSER_SERVE="npm run dev -- --port 4173"` for an app with a server. Use a port the user's own copy doesn't use. The page must already exist: for a new app, turn it on once the first page is there.
- Turn it off: `loop set <project> BROWSER_PAGE=`.
- An app that already has its own browser tests (Playwright, for example): run those through CHECK_CMD. The two can be used together.
- For an existing app, a first item that covers its main screens gives later items a safety net. Offer it.
- `loop browser <project>` runs them on the current copy at any time. Look at the screenshots it lists (desktop and phone size) yourself, and show them to the user if they want.
- When you find a problem by opening the page yourself, ask the builder for the fix and a browser test for it.

## Steps

1. `loop status <project>`. If it's draft, run the intake first (`playbooks/intake.md`). Read `prompts/_rules-code.md`. Then open the live view so the user can see who is working: `loop watch <project> --pane` (outside Rex it prints a command for them to run in another terminal; pass that on once).
2. **Pick the item.** Continue the current one if there is one. Otherwise choose the highest-priority item in AGENDA.md's Queue, or the one the user named (add it to the Queue first if it's new). It should be small enough to review in one sitting: split it if not. Tell the user which and why in two lines.
   **Say when it's done.** Write 2–5 "done when" points: what must be true for the item to be finished, each one something the auditor can check in the code, the tests or the running app ("The export button writes a CSV with one row per day", not "export works well"). Show them to the user and change what they correct; if the item leaves something open that would change a point, ask now. The auditor checks every point, and an unmet one fails the round.
   Then `loop set-current <project> A-0NN reports/a-0nn-slug.md --done-when "first point" --done-when "second point"` (add `--builder A` or `B` if the user picked a worker for this item; required with `ROLES=ask`). This makes a branch and a private working copy of the app in `worktree/`; the user's own checkout isn't touched.
3. **Build.** `loop build <project>` (`--note "…"` passes the user's direction to the builder and the auditor; it counts as the user's approval, so only put in it what the user actually said). It can take many minutes: run it in the background if your shell tool may time out. The loop commits the result to the item's branch and runs the project's checks. Read the output:
   - `AUTHOR_STATUS=BLOCKED D-xxx`: ask the user that question now, with the options and the worker's recommendation. Write their answer after `- Answer:` in DECISIONS.md, `loop commit <project> "Answer D-xxx"`, and run `loop build` again.
   - `NEEDS_OK=…` lists changed files that often involve a major decision. Look at those changes (`git -C <project>/worktree diff <base> -- <file>`). If one is major and wasn't approved, ask the user before going on, and record the answer as a decision in DECISIONS.md.
   - `CHECKS=` covers CHECK_CMD and, if they're on, the browser tests. The file it names has both.
   - `FIXES=n`: the checks failed at first, and the builder got n attempts to fix that before the audit (`CHECK_FIXES`, 2 by default; 0 turns it off). Mention it if n isn't 0.
   - `CHECKS=fail`: they still fail. Say what failed in one line. If the cause is this machine (Chrome missing, a port in use, a command not found), fix that with the user and run `loop build` again instead of spending an audit. Otherwise go on to the audit; the failure goes back to the builder either way.
   - **The command stops with "reached its usage limit"**: nothing is lost. Tell the user, with the reset time if it's shown, and offer to wait and run the same command again later. "Needs you to sign in again": ask them to open that agent once and sign in.
   Otherwise tell the user in a few lines what the app now does differently.
4. **Audit.** `loop review <project>`. The other worker audits the diff. A findings-only item (an audit or investigation whose deliverable is the change note) may change no code: the auditor then checks the note's claims against the code. Its fixes go to AGENDA.md as proposed items, and there is no pull request to open. The verdict is REVISE whenever the checks failed or a "done when" point isn't met, whatever the auditor said. `DONE_WHEN=` lines give the result for each point. For a point marked CAN'T TELL, check it yourself or tell the user how to.
5. **Show the user the audit**: each finding in one line, with whether you'd accept or reject it and why. Check disputed findings against the code yourself. The user can overrule; what they decide goes into the next `loop build --note`.
6. If the verdict is REVISE and fewer than MAX_ROUNDS audits are done, go back to step 3. First add anything your own checks found that the audit missed to the item's entry in AGENDA.md, and `loop commit <project> "Add findings to A-0NN"`: the builder rereads the item every round. (`--note` is only for the user's own direction.) If the user changes what "done" means, replace the list between rounds: `loop done-when <project> "first point" "second point"`. Never drop a point just because the builder can't meet it: that's the user's decision.
7. **Close.** Follow the kit's `prompts/close.md` yourself (outcome "pass" or "maxrounds"), then `loop finish-item <project> pass` (or `maxrounds`).
8. **Hand over.** Tell the user: what changed, how to try it, which "done when" points are met, the check result, and anything unresolved. Then ask whether to open a pull request. Only on a yes: `loop pr <project> A-0NN "Title"`, which pushes the branch and opens a PR (a draft if the item didn't pass). Never merge it: that's the user's.

New items branch from the app's base branch, so they don't include earlier items until the user merges those. If the next item depends on this one, wait for the merge.

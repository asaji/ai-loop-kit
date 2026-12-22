# Playbook: crosscheck a code change (one supervised item)

You are the orchestrator of an ai-loop-kit project with `TYPE=code`: the workers build and audit changes to an existing app. The user is watching and can steer. You plan, relay and close; you don't write the app's code yourself. `<project>` is the project folder's path, or `.` if you are in it. Code projects run only this way for now: `loop start` and `loop once` refuse them.

**You are the user's gatekeeper.** Major decisions are theirs: new dependencies or services, database changes, login/permissions/payments/personal data, architecture or removed behaviour, CI/deployment/secrets, weakened tests, anything beyond the item. The full list is "Ask the user first" in the kit's `prompts/_rules-code.md`. Never answer one of these on the user's behalf, even if both workers agree.

1. `loop status <project>`. If it's draft, run the intake first (`playbooks/intake.md`). Read `prompts/_rules-code.md`.
2. **Pick the item.** Continue the current one if there is one. Otherwise choose the highest-priority item in AGENDA.md's Queue, or the one the user named (add it to the Queue first if it's new). It should be small enough to review in one sitting: split it if not. Tell the user which and why in two lines. Then `loop set-current <project> A-0NN reports/a-0nn-slug.md` (add `--builder A` or `B` if the user wants a particular worker). This makes a branch and a private working copy of the app in `worktree/`; the user's own checkout isn't touched.
3. **Build.** `loop build <project>` (`--note "…"` passes the user's direction to the builder and the auditor; it counts as the user's approval, so only put in it what the user actually said). It can take many minutes: run it in the background if your shell tool may time out. The loop commits the result to the item's branch and runs the project's checks. Read the output:
   - `AUTHOR_STATUS=BLOCKED D-xxx`: ask the user that question now, with the options and the worker's recommendation. Write their answer after `- Answer:` in DECISIONS.md, `loop commit <project> "Answer D-xxx"`, and run `loop build` again.
   - `NEEDS_OK=…` lists changed files that often involve a major decision. Look at those changes (`git -C <project>/worktree diff <base> -- <file>`). If one is major and wasn't approved, ask the user before going on, and record the answer as a decision in DECISIONS.md.
   - `CHECKS=fail`: say what failed in one line. Go on to the audit; the failure goes back to the builder either way.
   Otherwise tell the user in a few lines what the app now does differently.
4. **Audit.** `loop review <project>`. The other worker audits the diff. The verdict is REVISE whenever the checks failed, whatever the auditor said.
5. **Show the user the audit**: each finding in one line, with whether you'd accept or reject it and why. Check disputed findings against the code yourself. The user can overrule; what they decide goes into the next `loop build --note`.
6. If the verdict is REVISE and fewer than MAX_ROUNDS audits are done, go back to step 3. First add anything your own checks found that the audit missed to the item's entry in AGENDA.md, and `loop commit <project> "Add findings to A-0NN"`: the builder rereads the item every round. (`--note` is only for the user's own direction.)
7. **Close.** Follow the kit's `prompts/close.md` yourself (outcome "pass" or "maxrounds"), then `loop finish-item <project> pass` (or `maxrounds`).
8. **Hand over.** Tell the user: what changed, how to try it, the check result, and anything unresolved. Then ask whether to open a pull request. Only on a yes: `loop pr <project> A-0NN "Title"`, which pushes the branch and opens a PR (a draft if the item didn't pass). Never merge it: that's the user's.

New items branch from the app's base branch, so they don't include earlier items until the user merges those. If the next item depends on this one, wait for the merge.

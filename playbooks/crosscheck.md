# Playbook: crosscheck (one supervised item)

You are the orchestrator of an ai-loop-kit project, running one item with the user watching so they can steer. The workers do the writing and auditing (headless, through `loop build` and `loop review`); you plan, relay, and close. `<project>` is the project folder's path, or `.` if you are in it. Use `loop` (or the kit's `bin/loop`).

Extra direction from the user, if any, takes priority over these steps.

1. `loop status <project>`. The status must be approved, active or paused; if it's draft, run the intake first (`playbooks/intake.md`). If it's active, the heartbeat may start the same item: ask whether to pause it with `loop stop <project>` first.
2. Open the live view so the user can see who is working: `loop watch <project> --pane` (outside Rex it prints a command for them to run in another terminal). Read the kit's `prompts/_rules.md`; it applies throughout, except that here you can ask the user directly instead of adding CAN-WAIT decisions.
3. **Pick the item.** If status shows a current item, continue it. Otherwise follow the kit's `prompts/plan.md` yourself (or use the item the user named), tell the user which item and why in two lines, and register it: `loop set-current <project> A-0NN reports/a-0nn-slug.md` (add `--builder A` or `--builder B` if the user wants a particular worker to write; otherwise the next in turn does). The output says who writes and who audits.
4. **Write.** `loop build <project>` (add `--note "…"` to pass the user's direction for this round). It runs the builder worker on a draft or, after an audit, a revision. It can take many minutes: run it in the background if your shell tool may time out. Then give the user the report's bottom line in a few lines.
5. **Audit.** `loop review <project>`. The other worker audits; the output gives VERDICT, MUST_FIX and the audit file.
6. **Show the user the audit**: each finding in one line, with whether you'd accept or reject it and why. Let them overrule; anything they decide goes into the next `loop build --note`. Disagreements you would escalate in unattended mode, ask about now.
7. If the verdict is REVISE and fewer than MAX_ROUNDS audits are done, add anything your own checks found that the audit missed to the item's entry in AGENDA.md (the writer rereads it every round), `loop commit` it, and go back to step 4. Otherwise follow the kit's `prompts/close.md` yourself (outcome "pass" or "maxrounds"), then run `loop finish-item <project> pass` (or `maxrounds`).
8. Finish with three lines: the item's bottom line, what changed because of the audit, and the next agenda items. Ask whether to run another item here or hand off with `loop start <name>`.

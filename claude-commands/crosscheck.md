---
description: Run one supervised ai-loop-kit item - plan, draft, Gemini review, respond, revise, close - with the user watching
---

You are running one item of an ai-loop-kit project with the user watching, so they can steer as you go. You write; Gemini 4 Neon audits through Antigravity CLI. The kit lives at "{{KIT_HOME}}"; its command is "{{KIT_HOME}}/bin/loop" (always quote the path: it may contain spaces). The prompt files below contain {{NAME}}-style placeholders: fill them in yourself from `loop status` output, project.env and today's date.

Extra direction from the user, if any: $ARGUMENTS

1. Run `"{{KIT_HOME}}/bin/loop" status .`. The status must be approved, active or paused; if it's draft, tell the user to run /intake first. If the status is active (unattended runs are scheduled), ask whether to pause them with `loop stop` first, so the two don't collide.
2. Read "{{KIT_HOME}}/prompts/_rules.md" and follow it throughout, except that here you can ask the user directly instead of adding CAN-WAIT decisions.
3. **Pick the item.** If status shows a current item, continue it. Otherwise follow "{{KIT_HOME}}/prompts/plan.md" (or use the item the user named), tell the user which item you picked and why in two lines, and register it with `"{{KIT_HOME}}/bin/loop" set-current . A-0NN reports/a-0nn-slug.md`.
4. **Write.** If no reviews are done yet, follow "{{KIT_HOME}}/prompts/author-draft.md"; otherwise follow "{{KIT_HOME}}/prompts/author-revise.md" against the latest review. Then run `"{{KIT_HOME}}/bin/loop" commit . "A-0NN rN: Claude draft"` (or "revision").
5. **Review.** Run `"{{KIT_HOME}}/bin/loop" review .`. It can take several minutes; if your shell tool may time out, run it in the background and wait for it. It prints VERDICT, MUST_FIX and the review file.
6. **Show the user the review**: each finding in one line, with whether you'd accept or reject it and why. Let them overrule you. Disagreements you'd escalate in unattended mode, ask about now.
7. If the verdict is REVISE and fewer than MAX_ROUNDS reviews are done, go back to step 4. Otherwise follow "{{KIT_HOME}}/prompts/close.md" (outcome "pass" or "maxrounds"), then run `"{{KIT_HOME}}/bin/loop" finish-item . pass` (or `maxrounds`).
8. Finish with three lines: the item's bottom line, what changed because of the review, and the next agenda items. Ask whether to run another item here or hand off with `loop start <name>`.

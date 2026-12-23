# Step: fix the failed checks

Item: {{ITEM}} (find it in AGENDA.md). Change note: {{REPORT}}. You just built or revised this change (round {{ROUND}}), and the checks the loop runs afterwards failed. Fix that now, before {{REVIEWER_LABEL}} audits it. This is attempt {{FIX}} of at most {{CHECK_FIXES}}.

Done when (the auditor checks every point; the list is the orchestrator's, so don't edit its file):
{{DONE_WHEN}}

Direction from the user for this round: {{DIRECTION}}

1. Read the check results below and find the cause in worktree/. Read the code involved before changing it. The results may name files outside the current folder: you can't open those, so work from the output.
2. Fix the code, not the test. Change a test only if the test itself is wrong, and say why in the change note. Never delete, skip or loosen a check to make it pass.
3. Change only what the failure needs. If the fix is on the "Ask the user first" list, add a BLOCKING decision instead.
4. If the failure isn't caused by this change or can't be fixed in the code (a missing tool, for example), change nothing in worktree/ and explain it under "Risks and open points" in {{REPORT}}.
5. Update {{REPORT}} if it no longer matches the code.
6. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx if step 3 applied.

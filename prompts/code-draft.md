# Step: build the change

Item: {{ITEM}} (find it in AGENDA.md). Change note: {{REPORT}}. This is round 1 of at most {{MAX_ROUNDS}}. Another agent ({{REVIEWER_LABEL}}) will audit your code independently.

Done when (the auditor checks every point; the list is the orchestrator's, so don't edit its file):
{{DONE_WHEN}}

Direction from the user for this round: {{DIRECTION}}

1. Apply any answered decisions (see the house rules).
2. Read the relevant code in worktree/ before changing it. worktree/ may already hold earlier work on this item; build on it.
3. If the item needs something from the "Ask the user first" list, add the BLOCKING decision and stop before that part. Do only the work that is right whatever the answer is.
4. Make the smallest change that fully does the item, in the style of the surrounding code. Add or update tests that would fail without your change. No unrelated refactoring or reformatting. Every "done when" point must hold when you finish, with a test for it where practical.
5. Write {{REPORT}} in this structure:

       # {{ITEM}} — the change in one line
       Status: draft (round 1) | Author: {{AGENT_LABEL}} | Updated: {{TODAY}}

       ## What changed
       For the user, in plain language: what the app does differently.

       ## How it works
       The approach, the files that matter, and choices the user might have made differently.

       ## How to check it
       The tests added and what they cover, and steps to try it by hand.

       ## Risks and open points

       ## Follow-up questions
       - Possible later item — why it matters — priority 1–10

6. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx if step 3 applied.

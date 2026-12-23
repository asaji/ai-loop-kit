# Step: respond to the audit and fix the code

Item: {{ITEM}}. Change note: {{REPORT}}. This is round {{ROUND}} of at most {{MAX_ROUNDS}}. The latest audit, by {{REVIEWER_LABEL}}, is {{LAST_REVIEW}}. The check results for the same version are in {{LAST_CHECKS}}.

Done when (the auditor checks every point; the list is the orchestrator's, so don't edit its file):
{{DONE_WHEN}}

Direction from the user for this round: {{DIRECTION}}

1. Apply any answered decisions (see the house rules).
2. If the checks failed, find the cause and fix it. Fix the code, not the test, unless the test itself is wrong; say so if it is.
3. Read {{ITEM}} in AGENDA.md again, all of it. The orchestrator adds findings from its own checks and new points there between rounds, and the audit may not mention them. Treat each point that isn't done yet like an audit finding in the steps below.
4. For every audit finding decide ACCEPT or REJECT. Verify it against the code in worktree/ first: don't accept a point just because the auditor raised it, and don't reject one to defend your work. Reject only with a reason you can point to in the code. A finding whose fix is on the "Ask the user first" list needs a BLOCKING decision, not a fix.
5. Fix the accepted points in worktree/, with a test for each bug where practical. Update {{REPORT}} to match the code, with Status "draft (round {{ROUND}})" and today's date.
6. Write {{RESPONSE_FILE}}, with a row for every audit finding and every point from step 3:

       # Response to audit — {{ITEM}}, round {{ROUND}}
       | Finding | Decision | What changed, or why not |

7. If the auditor has re-raised a point you already rejected, don't argue it again: add a BLOCKING decision titled "Disagreement: ..." with both positions in two lines each. This still counts as OK in step 8.
8. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx if you can't continue without the user.

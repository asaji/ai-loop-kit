# Step: respond to the audit and revise

Item: {{ITEM}}. Report file: {{REPORT}}. This is round {{ROUND}} of at most {{MAX_ROUNDS}}. The latest audit, by {{REVIEWER_LABEL}}, is {{LAST_REVIEW}}.

Done when (the auditor checks every point; the list is the orchestrator's, so don't edit its file):
{{DONE_WHEN}}

Direction from the user for this round: {{DIRECTION}}

1. Apply any answered decisions (see the house rules).
2. Read {{ITEM}} in AGENDA.md again, all of it. The orchestrator may have added points there between rounds that the audit does not mention. Treat each point that isn't done yet like an audit finding in the steps below.
3. Read the audit. For every finding decide ACCEPT or REJECT. Don't accept a point just because the auditor raised it, and don't reject one to defend your draft: check it. Verify contested figures with web search. Reject only with a reason or evidence you can state.
4. Revise {{REPORT}} for the points you accepted. Update its Status line to "draft (round {{ROUND}})" and the date.
5. Write {{RESPONSE_FILE}}, with a row for every audit finding and every point from step 2:

       # Response to audit — {{ITEM}}, round {{ROUND}}
       | Finding | Decision | What changed, or why not |

6. Disagreements: if the auditor has re-raised a point you already rejected in an earlier round, don't argue it a third time. Add a BLOCKING decision titled "Disagreement: ..." that states both positions in two lines each, and mark the affected text [disputed: D-xxx]. This still counts as OK in step 8, because the rest of the work can continue.
7. If you can't continue this item at all without the user, add a BLOCKING decision as in the draft step.
8. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx only if step 7 applied.

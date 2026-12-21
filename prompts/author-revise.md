# Step: respond to the audit and revise

Item: {{ITEM}}. Report file: {{REPORT}}. This is round {{ROUND}} of at most {{MAX_ROUNDS}}. The latest audit, by {{REVIEWER_LABEL}}, is {{LAST_REVIEW}}.

Direction from the user for this round: {{DIRECTION}}

1. Apply any answered decisions (see the house rules).
2. Read the audit. For every finding decide ACCEPT or REJECT. Don't accept a point just because the auditor raised it, and don't reject one to defend your draft: check it. Verify contested figures with web search. Reject only with a reason or evidence you can state.
3. Revise {{REPORT}} for the points you accepted. Update its Status line to "draft (round {{ROUND}})" and the date.
4. Write {{RESPONSE_FILE}}:

       # Response to audit — {{ITEM}}, round {{ROUND}}
       | Finding | Decision | What changed, or why not |

5. Disagreements: if the auditor has re-raised a point you already rejected in an earlier round, don't argue it a third time. Add a BLOCKING decision titled "Disagreement: ..." that states both positions in two lines each, and mark the affected text [disputed: D-xxx]. This still counts as OK in step 7, because the rest of the work can continue.
6. If you can't continue this item at all without the user, add a BLOCKING decision as in the draft step.
7. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx only if step 6 applied.

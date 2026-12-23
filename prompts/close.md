# Step: close the item

Item {{ITEM}} is finished. It was written by {{BUILDER_LABEL}} and audited by {{REVIEWER_LABEL}}. Outcome: {{OUTCOME}} after {{ROUND}} audit round(s) ("pass" means the auditor found no must-fix problems; "maxrounds" means the round limit was reached first). Report: {{REPORT}}. Latest audit: {{LAST_REVIEW}}.

1. Apply any answered decisions (see the house rules).
2. In {{REPORT}}, set the Status line to "final ({{OUTCOME}}, {{ROUND}} rounds) | Author: {{BUILDER_LABEL}} | Audit: {{REVIEWER_LABEL}} | Updated: {{TODAY}}". If MUST-FIX findings or "done when" points marked NOT MET in the latest audit are still unresolved, add a short "## Unresolved audit points" section listing them, and add one BLOCKING "Disagreement: ..." decision covering them unless one already exists.
3. In AGENDA.md, move {{ITEM}} to "## Done" as:
   `- [x] {{ITEM}} | <question> → {{REPORT}} (closed {{TODAY}}, {{OUTCOME}} r{{ROUND}})`
4. Turn the report's "Follow-up questions" and the audit's "Gaps worth a new agenda item" into new agenda items, each with the next free id and the format
   `- [ ] A-0NN | p:<priority 1–10> | depth:<this item's depth + 1> | parent:{{ITEM}} | <question>`
   Skip duplicates of existing items, anything deeper than {{MAX_DEPTH}}, and anything clearly outside BRIEF.md's scope. Autonomy is "{{AUTONOMY}}": in "propose" mode every new item goes under "## Proposed" (with "- [?]" instead of "- [ ]"); otherwise in-scope items with priority 6 or more go under "## Queue" and the rest under "## Proposed".
5. Add a dated entry at the top of the log in CHANGELOG.md, below its instructions:

       ## {{TODAY}} — {{BUILDER_LABEL}} + {{REVIEWER_LABEL}} (orchestrator: {{ORCH_LABEL}}) — {{ITEM}} closed
       - Conclusion in one line
       - Rounds and outcome; the most important change the audit caused
       - New agenda items added (ids)

6. Don't rewrite SUMMARY.md in this step.

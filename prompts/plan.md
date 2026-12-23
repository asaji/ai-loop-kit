# Step: plan the next item

Choose the single next agenda item to work on. Read BRIEF.md, AGENDA.md, DECISIONS.md, SUMMARY.md and the list of reports in reports/.

Items parked while they wait for the user:{{PARKED}}

Rules:
1. Eligible items are in AGENDA.md under "## Queue", marked "- [ ]", not parked, with depth no more than {{MAX_DEPTH}}.
2. Autonomy for this project is "{{AUTONOMY}}":
   - propose: pick only from the Queue. Never move items out of "## Proposed"; the user does that.
   - scoped: before picking, you may move items from "## Proposed" into the Queue if they are clearly inside BRIEF.md's scope, have priority 6 or more and depth no more than {{MAX_DEPTH}}. Leave anything near the edge of the scope in Proposed and, if there isn't one already, add a CAN-WAIT decision asking the user whether to pursue it.
   - open: like scoped, but without the scope-edge restriction (depth limit still applies).
3. Pick the highest priority. Break ties by what most advances BRIEF.md's "Definition of done".
4. If an item would duplicate finished work, move it to "## Dropped" with a short reason instead.
5. Choose NONE if nothing eligible remains, or if the reports and SUMMARY.md already meet every point of the Definition of done.

6. Write 2–5 "done when" points for the item: what must be true for it to be finished, each one something the auditor can check in the finished report (a question answered, a comparison made, a figure sourced). Take them from the item and BRIEF.md. Don't add scope, and leave out what the house rules already require of every report.

Then write the file .loop/tmp/next containing these lines, with one DONE_WHEN line for each point:

    ITEM: A-012
    REPORT: reports/a-012-short-slug.md
    DONE_WHEN: The report states the cost per case for both options, each with a source.
    DONE_WHEN: It says which option is cheaper at the user's own case volume.

or exactly one line:

    NONE: one-sentence reason

Use lowercase letters, digits and hyphens in the slug. Do not start writing the report in this step: a worker does that. Only edit AGENDA.md, DECISIONS.md and .loop/tmp/next.

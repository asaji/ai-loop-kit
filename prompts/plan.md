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

Then write the file .loop/tmp/next containing exactly two lines:

    ITEM: A-012
    REPORT: reports/a-012-short-slug.md

or exactly one line:

    NONE: one-sentence reason

Use lowercase letters, digits and hyphens in the slug. Do not start writing the report in this step: a worker does that. Only edit AGENDA.md, DECISIONS.md and .loop/tmp/next.

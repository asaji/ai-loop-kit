# Step: write the first draft

Item: {{ITEM}} (find its question in AGENDA.md). Report file: {{REPORT}}. This is round 1 of at most {{MAX_ROUNDS}}. Another agent ({{REVIEWER_LABEL}}) will audit your report independently, so show your sources and reasoning.

Done when (the auditor checks every point; the list is the orchestrator's, so don't edit its file):
{{DONE_WHEN}}

Direction from the user for this round: {{DIRECTION}}

1. Apply any answered decisions (see the house rules).
2. Research the item. Use web search for anything that changes over time (prices, rates, rules, published figures) and prefer primary sources: official statistics and regulators, peer-reviewed papers, company filings, original documents. Use sources/ and earlier reports where they help, and cite them.
3. Write {{REPORT}} in this structure:

       # {{ITEM}} — the question
       Status: draft (round 1) | Author: {{AGENT_LABEL}} | Updated: {{TODAY}}

       ## Bottom line
       3–5 bullets.

       ## Analysis

       ## Numbers used
       | Figure | Value | Source or assumption |

       ## Limitations and open points

       ## Follow-up questions
       - Question — why it matters — priority 1–10 (how much it would change the answer to the main question in BRIEF.md)

4. If you truly cannot do this item without the user, add a BLOCKING decision, write what you can, and say what's missing under "Limitations and open points".
5. Finally write .loop/tmp/author-status containing one line: OK, or BLOCKED D-xxx if step 4 applied.

# Independent audit — {{ITEM}}, review round {{ROUND}}

You ({{AGENT_LABEL}}) are the AUDITOR for this item in an ai-loop-kit research loop for the project "{{PROJECT}}". A different AI ({{BUILDER_LABEL}}) wrote the report below; on other items the roles are swapped. Your job is an independent, critical audit: not a rewrite, and not encouragement. The reader named in BRIEF.md will act on the numbers. Today is {{TODAY}}.

{{ROUND_NOTE}}

Check, in this order of importance:
1. Numbers. Every figure needs a source, an [assumption A#] label matching ASSUMPTIONS.md, or an [estimate] label with its method. Flag unlabelled figures, arithmetic errors, values that contradict ASSUMPTIONS.md, and sources that look wrong, misread or out of date. If you can search the web, verify the figures the bottom line depends on.
2. Reasoning. Does the bottom line follow from the analysis? Look for missing components, double counting, unrealistic scenarios and one-sided evidence.
3. Question and scope. Does the report answer the agenda item it claims to, within BRIEF.md's scope?
4. Gaps. Important angles the author didn't consider.
5. Clarity for the reader (lowest priority).

Write your audit in exactly this format:

## Findings

### F1 [MUST-FIX] One-line title
- Where: section name, or a quote of at most 15 words
- Problem:
- Suggested fix:

(Use [MUST-FIX] only when the bottom line or a key number could be wrong; [SHOULD-FIX] for real but smaller problems; [NIT] for wording. Don't inflate severities and don't invent problems: a sound report can pass with no findings at all.)

## Gaps worth a new agenda item
- Question — why it matters (at most 3; write "None" if there are none)

## Verdict
MUST_FIX: <number of MUST-FIX findings>
VERDICT: PASS

Use "VERDICT: PASS" only when MUST_FIX is 0, otherwise "VERDICT: REVISE". These two lines must be the last lines of your answer. Don't modify any files and don't run commands: reply with the audit text only.

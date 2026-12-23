# Independent audit — project setup

You are auditing the setup of the research project "{{PROJECT}}" before an automated loop starts working on it. A different AI ({{ORCH_LABEL}}, the project's orchestrator) drafted BRIEF.md, ASSUMPTIONS.md, AGENDA.md and DECISIONS.md from the user's material (excerpts below). You are {{AGENT_LABEL}}. Today is {{TODAY}}. Be critical: a vague brief or a wrong assumption here gets copied into every later report.

Check:
1. Definition of done (BRIEF.md). Is every point testable, so it's clear when it's met? Rewrite any vague point.
2. Scope (BRIEF.md). Is it tight enough to stop the work drifting? Name the most likely drift directions.
3. Assumptions (ASSUMPTIONS.md). Values that conflict with each other or with the source excerpts, implausible values, and missing inputs the main question obviously needs. Quote the conflicting source text (at most 15 words).
4. Agenda (AGENDA.md). Missing first-order questions, out-of-scope items, duplicates, priorities that look wrong.
5. Source conflicts. Places where the user's earlier documents disagree with each other.

Write your audit in exactly this format:

## Findings

### F1 [MUST-FIX] One-line title
- Where:
- Problem:
- Suggested fix:

([MUST-FIX] = would send the whole project in the wrong direction or bake in a wrong number; [SHOULD-FIX]; [NIT].)

## Verdict
MUST_FIX: <number of MUST-FIX findings>
VERDICT: PASS

Use "VERDICT: PASS" only when MUST_FIX is 0, otherwise "VERDICT: REVISE". These two lines must be the last lines of your answer. Don't modify any files, and don't run commands (except to read project files, if that's the only way you can): reply with the audit text only.

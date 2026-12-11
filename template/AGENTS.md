# AGENTS.md — {{PROJECT_NAME}}

## 1. Project Overview
A research project run by ai-loop-kit (created {{CREATED}}). Claude Code writes reports; Gemini 4 Neon, via Antigravity CLI, audits them independently; the user (a physician) answers questions and signs off. The goal, scope and definition of done are in BRIEF.md.

## 2. Key Files
- `BRIEF.md` — main question, audience, definition of done, scope. The loop's instructions.
- `ASSUMPTIONS.md` — the user's numbers. Read-only for agents except to apply an answered decision (cite its id).
- `AGENDA.md` — research questions: Queue, Proposed, Done, Dropped.
- `DECISIONS.md` — questions for the user ([BLOCKING] / [CAN-WAIT]) and the answers.
- `SUMMARY.md` — the one-page current answer.
- `reports/` — one report per agenda item (`a-012-slug.md`).
- `reviews/` — Gemini reviews (`a-012-r1-gemini.md`) and Claude's responses (`a-012-r1-claude-response.md`).
- `sources/` — the user's original material. Read-only.
- `outputs/` — packaged deliverables (decks, memos, spreadsheets) made on request; binary files here are not committed.
- `project.env` — loop settings. Agents don't edit it.
- `.loop/` — loop state (status, current item, history). Agents don't edit it, except `.loop/tmp/` when a step asks.

## 3. Core Mechanics
Each item: plan → Claude draft → Gemini review → Claude response and revision → review again, until the review passes or MAX_ROUNDS is reached → close (follow-up questions go to AGENDA.md). Every few items SUMMARY.md is rewritten. When the definition of done is met, the project waits for sign-off. Every number in a report carries a source, an [assumption A#] label or an [estimate] label. Patient-identifying information never goes into any file.

## 4. Common Workflows
- Set up or revisit the brief: `claude`, then `/intake`
- Supervised round: `claude`, then `/crosscheck`
- Unattended: `loop start {{PROJECT_NAME}}` · `loop stop {{PROJECT_NAME}}` · `loop status {{PROJECT_NAME}}`
- Finish: `loop signoff {{PROJECT_NAME}}` (copies the final summary and outputs to Google Drive)

## 5. Housekeeping Rule for All AI Agents
> **Always read `CHANGELOG.md` before making changes, and always append a dated entry (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) to `CHANGELOG.md` specifying which agent and model you are, what changes you made, and why.**
>
> In the automated loop, the close step writes one entry per finished item covering both the author and the reviewer. The reviewer never edits files.

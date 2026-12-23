# AGENTS.md — {{PROJECT_NAME}}

## 0. If you are an AI agent opened in this folder: you are the orchestrator
This is an ai-loop-kit project (kit: `{{KIT_HOME}}`). Whichever agent the user opens here (Claude Code, Codex or Antigravity) acts as the project's **orchestrator**: the user talks to you to see where things stand, answer questions, give direction and run supervised steps.

1. Run `loop status .` (the `loop` command; if it isn't on PATH use `"{{KIT_HOME}}/bin/loop"`).
2. `ORCHESTRATOR=` in project.env names the agent that runs the orchestrator's unattended steps. If that isn't you, tell the user in one line and offer `loop set . ORCHESTRATOR=<your agent>`; either way you can still act as the orchestrator in this conversation.
3. If the status is **draft**, the brief isn't set up yet: follow `{{KIT_HOME}}/playbooks/intake.md`.
4. Otherwise follow `{{KIT_HOME}}/playbooks/orchestrator.md`. For one supervised item, follow `{{KIT_HOME}}/playbooks/crosscheck.md`.
5. If project.env has `TYPE=code`, this project changes an app instead of writing reports. Use `{{KIT_HOME}}/playbooks/crosscheck-code.md` for items and `{{KIT_HOME}}/prompts/_rules-code.md` as the rules. Reports are change notes, and `worktree/` is the loop's private copy of the app. Major decisions always go to the user. Before the first item, ask them for the building mode (who builds, who audits) as that playbook describes.

## 1. Project Overview
A project run by ai-loop-kit: research, or changes to an app if project.env has `TYPE=code` (created {{CREATED}}). An orchestrator agent plans the work and keeps the files in order; of two worker agents, one writes the report (or the code) for an agenda item and the other audits it; the user answers questions and signs off. Who plays which part is set in `project.env` (`ORCHESTRATOR`, `WORKER_A`, `WORKER_B`, `ROLES`). The goal, scope and definition of done are in BRIEF.md.

## 2. Key Files
- `BRIEF.md` — main question, audience, definition of done, scope. The loop's instructions.
- `ASSUMPTIONS.md` — the user's numbers. Read-only for agents except to apply an answered decision (cite its id).
- `AGENDA.md` — research questions: Queue, Proposed, Done, Dropped.
- `DECISIONS.md` — questions for the user ([BLOCKING] / [CAN-WAIT]) and the answers.
- `SUMMARY.md` — the one-page current answer.
- `reports/` — one report per agenda item (`a-012-slug.md`).
- `reviews/` — each item's "done when" list (`a-012-done-when.md`, changed only with `loop done-when`), audits (`a-012-r1-review.md`) and the author's responses (`a-012-r1-response.md`). Each file names the agent that wrote it.
- `sources/` — the user's original material. Read-only.
- `outputs/` — packaged deliverables (decks, memos, spreadsheets) made on request; binary files here are not committed.
- `project.env` — loop settings. Change them only with `loop set` and only when the user asks.
- `.loop/` — loop state (status, current item, history, logs). Agents don't edit it, except `.loop/tmp/` when a step asks.

## 3. Core Mechanics
Each item: the orchestrator plans → the builder worker drafts → the other worker audits → the builder responds point by point and revises → audit again, until the audit passes or MAX_ROUNDS is reached → the orchestrator closes it (follow-up questions go to AGENDA.md). With `ROLES=alternate` the workers swap roles every item, with `fixed` worker A always writes, and with `ask` the user picks for each supervised item. Every few items the orchestrator rewrites SUMMARY.md. When the definition of done is met, the project waits for sign-off. Every number in a report carries a source, an [assumption A#] label or an [estimate] label. Personal or confidential information about identifiable people never goes into any file.

## 4. Common Workflows
- Talk to the loop: open the orchestrator here (`loop open {{PROJECT_NAME}}` opens its Rex session)
- Run: `loop start {{PROJECT_NAME}}` · pause: `loop stop {{PROJECT_NAME}}` · `loop status {{PROJECT_NAME}}`
- Live view of the agents: `loop watch {{PROJECT_NAME}}` (`--pane` opens it beside this pane in Rex)
- Apps: browser tests run after every build when `BROWSER_PAGE` is set; `loop browser {{PROJECT_NAME}}` runs them now
- Tokens used: `loop usage {{PROJECT_NAME}}`
- After answering a question: `loop nudge {{PROJECT_NAME}}` (the heartbeat runs now instead of at its next tick)
- Change the team or limits: `loop set {{PROJECT_NAME}} WORKER_B=codex` (any project.env key)
- Finish: `loop signoff {{PROJECT_NAME}}` (copies the final summary and outputs to the export folder, if one is set)

## 5. Housekeeping Rule for All AI Agents
> **Always read `CHANGELOG.md` before making changes, and always append a dated entry (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) to `CHANGELOG.md` specifying which agent and model you are, what changes you made, and why.**
>
> In the automated loop, the close step writes one entry per finished item covering the author, the auditor and the orchestrator. Auditors never edit files.

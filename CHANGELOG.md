# Changelog — ai-loop-kit

This file records dated architectural decisions, bug fixes, and changes for both human developers and AI coding agents (Antigravity, Claude Code, OpenAI Codex, etc.).

> **Instruction for AI Agents:** Whenever you modify this repository, append a new dated section (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) at the top of the log below documenting which agent/model made the changes, what changed, and why.

## 2026-12-21 — Claude (Opus 5.5, Claude app) — Orchestrator + two cross-checking workers; Rex; agent-led setup
- **Agent / Tool:** Claude in the Claude app
- **Model:** Claude Opus 5.5
- **Team per project:** `ORCHESTRATOR`, `WORKER_A`, `WORKER_B` and `ROLES` in project.env. The orchestrator runs plan, close and summary and is the agent the user talks to; the workers alternate writer/auditor every item (`ROLES=alternate`, default) or worker A always writes (`fixed`). Supported agents: Claude Code, OpenAI Codex CLI, Antigravity CLI (new `lib/agents.sh`). Antigravity never edits files: in writing steps it answers in `<<<FILE: …>>>` blocks that the loop applies to the allowed files only (with a truncation guard).
- **Rex:** new `HEARTBEAT` setting (`rex` default, `launchd`, `terminal`). `loop run` is a foreground heartbeat that reports working / waiting on you / done / error to Rex with the Program Status escape sequence (OSC 7501); `loop start` opens a Rex session per project (orchestrator, heartbeat and worker log panes). New `loop open`, `loop nudge`. ntfy is now optional (`NOTIFY=none` by default).
- **Easier start:** open claude, codex or agy in the kit folder and say "start a loop": AGENTS.md section 0 (and CLAUDE.md / GEMINI.md) point to `playbooks/start.md`, which checks the setup (`loop doctor`), asks for the agents, orchestrator, roles, heartbeat and alerts, applies them (`loop config`, `newloop --orchestrator --workers --roles`) and runs the intake. Playbooks (`start`, `intake`, `crosscheck`, `orchestrator`) are agent-neutral; the Claude Code commands are thin wrappers. Projects' AGENTS.md make whichever agent is opened in them the orchestrator.
- **Supervised steps:** `loop build [--note]` (the builder worker writes or revises), `loop review` (the other worker audits), `loop set-current --builder A|B`; `loop set` (validated project.env changes) and `loop config` (validated kit.env changes; rejects shell syntax because kit.env is sourced).
- **Reusable by anyone:** prompts and docs no longer assume a physician reader or Claude/Gemini roles; Drive export generalized to `EXPORT_DIR`; installer no longer looks for a personal Drive folder or pushes the kit. Audit files renamed to `reviews/a-012-r1-review.md` / `-response.md` (they name the agent inside). Older kit.env names (AUTHOR_*, REVIEW_*, DRIVE_EXPORT_DIR) still work.
- **Tests:** `tests/mock_agent.py` stands in for all three CLIs (plus `mock-rex`); `tests/smoke.sh` covers the default team with alternating roles, an Antigravity orchestrator with Codex/Claude workers and fixed roles, file-block safety, settings validation, the Rex session and heartbeat status. Codex `exec` flags checked against `codex exec --help`; Claude flags against `claude --help`; Rex and Antigravity flags from their documentation (not run here).
- Why: the user wanted to start loops by opening any of the three agents in the repo and answering a few questions, with an orchestrator they can talk to in Rex and two workers that cross-check each other, and the kit to be easy for others to reuse.

## 2026-12-11 — Claude (Opus 5.5, Claude app) — Published to GitHub
- **Agent / Tool:** Claude in the Claude app
- **Model:** Claude Opus 5.5
- Pushed the kit to the private repo asaji/ai-loop-kit. README setup now clones from GitHub and explains how to update the kit; `install.sh --github` no longer tries to recreate a repo that already exists.

## 2026-12-11 — Claude (Opus 5.5, Claude app) — Initial version
- **Agent / Tool:** Claude in the Claude app
- **Model:** Claude Opus 5.5
- Built the kit: `loop` and `newloop` commands, step prompts for Claude (plan, draft, revise, close, summary) and Gemini (review, intake review), the project template following the AGENTS.md / CHANGELOG.md / CLAUDE.md convention, `/intake` and `/crosscheck` Claude Code commands, launchd scheduling, ntfy notifications with quiet hours and digests, parking of items blocked on a decision, and sign-off export to Google Drive.
- Why: replace the manual two-terminal relay between Claude Code and Antigravity with an automated author/auditor loop that branches into follow-up questions within limits and asks Akhil for decisions on his phone.
- Design choices: projects live outside iCloud (git and sync conflict); the reviewer gets its material in the prompt and never edits files; unattended Claude steps have no shell access; Neon is pinned through `REVIEW_MODEL_ARGS` because agy's model flag needs confirming with `agy --help`; `agy -p` is retried under a pseudo-terminal because of reported non-TTY output issues.
- Tested with `tests/smoke.sh` (stand-in claude/agy): approval gate, intake review, parking and resuming on an answered decision, review rounds, follow-up questions, failure pause, daily cap, sign-off and Drive export.

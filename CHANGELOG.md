# Changelog — ai-loop-kit

This file records dated architectural decisions, bug fixes, and changes for both human developers and AI coding agents (Antigravity, Claude Code, OpenAI Codex, etc.).

> **Instruction for AI Agents:** Whenever you modify this repository, append a new dated section (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) at the top of the log below documenting which agent/model made the changes, what changed, and why.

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

# AGENTS.md — ai-loop-kit

## 1. Project Overview
ai-loop-kit automates a maker–checker loop between two AI models for research projects: Claude Code (author) writes and revises reports; Gemini 4 Neon via Antigravity CLI (`agy`, reviewer) audits each one independently; the user answers questions from DECISIONS.md and signs off. Projects branch into follow-up questions within limits and stop at a definition of done set in each project's BRIEF.md.

Stack: bash (must stay compatible with macOS's bash 3.2), perl and standard Unix tools, git, launchd for scheduling, ntfy for phone notifications, GitHub CLI for private repos. No other runtime dependencies. Python is used only by the test mocks.

The kit is the engine; each project is a separate repo created from `template/` by `newloop`. Projects use the installed kit, so improving a prompt or script here changes every project from its next run.

## 2. Key Files
- `bin/loop` — every runtime command: tick (one scheduled run), once, start/stop (launchd), status/list, review, review-intake, set-current, finish-item, commit, approve, reopen, digest, signoff, notify-test.
- `bin/newloop` — creates `$PROJECTS_DIR/<name>` from `template/`, optionally copying an existing folder into `sources/`, runs `git init`, and creates a private GitHub repo with `gh`.
- `lib/common.sh` — config loading, safe reading of project.env, logging, `with_timeout` (perl alarm, because macOS has no `timeout`), ANSI stripping, ntfy notifications, quiet hours.
- `prompts/` — step prompts. `{{NAME}}` placeholders are filled from `P_NAME` environment variables by `render` in bin/loop. `_rules.md` is prepended to every Claude step.
- `claude-commands/` — `/intake` and `/crosscheck`; install.sh copies them to `~/.claude/commands/` with `{{KIT_HOME}}` filled in.
- `template/` — a project's starting files (BRIEF, ASSUMPTIONS, AGENDA, DECISIONS, SUMMARY, project.env, AGENTS/CLAUDE/CHANGELOG/README).
- `config/kit.env.example` — settings; `config/kit.env` is the local copy (git-ignored).
- `install.sh` — one-time setup.
- `tests/` — `smoke.sh` runs a whole project cycle with `mock-claude` and `mock-agy`.

## 3. Core Mechanics
- **State** lives in each project's files. `.loop/status` (draft → approved → active ⇄ paused → signoff → dormant), `.loop/current` (ITEM, REPORT, ROUND = reviews done, VERDICT = last verdict), `.loop/parked/A-xxx` (item waiting on a decision, `WAITING=D-xxx`), `.loop/history.tsv` (planned / reviewed / closed / parked / resumed / failed / signoff), `.loop/notified` (decision ids already announced). Runtime-only files (lock, tmp, logs, notification queues, failure counter) are git-ignored.
- **One tick**: lock → `git pull --rebase` → if active: daily cap check → unpark items whose decision is answered → plan (if no current item) → work the item: author (draft or revise) → review → … until PASS or MAX_ROUNDS → close → summary every SUMMARY_EVERY closures → convergence check. Then announce new decisions, commit, send notifications, push.
- **Contracts between the script and the models** are small files in `.loop/tmp/`: `next` (`ITEM:`/`REPORT:` or `NONE:`), `author-status` (`OK` / `BLOCKED D-xxx`), `summary-status` (`CONVERGED: yes|no`). Review verdicts are parsed from the last `MUST_FIX:` and `VERDICT:` lines.
- **Safety**: Claude runs headless with `--permission-mode acceptEdits` and `--allowedTools` limited to file and web tools (no Bash). The reviewer gets all material inside its prompt; any file it changes is stashed. project.env is parsed, never sourced. Three consecutive failures pause the project.
- **Reviewer fallback**: if `agy -p` prints nothing (known non-TTY issue), the review is retried once under `script` (pseudo-terminal) and ANSI codes are stripped. `REVIEW_CMD` replaces agy entirely.

## 4. Common Workflows
- Install: `./install.sh` (add `--github` to push the kit to a private repo)
- Test without AI calls: `bash tests/smoke.sh`
- Lint: `shellcheck -s bash bin/loop bin/newloop install.sh lib/common.sh`
- Try a change on a real project without the schedule: `loop once <project>`
- After editing `claude-commands/`, re-run `./install.sh` to reinstall them.

## 5. Housekeeping Rule for All AI Agents
> **Always read `CHANGELOG.md` before making changes, and always append a dated entry (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) to `CHANGELOG.md` specifying which agent and model you are, what changes you made, and why.**

Also: keep scripts bash 3.2 compatible (no associative arrays, `mapfile`, `${var,,}`, `sed -i`; expand possibly-empty arrays as `${a[@]+"${a[@]}"}`), and run `tests/smoke.sh` after changing `bin/`, `lib/` or the step contracts.

# AGENTS.md — ai-loop-kit

## 0. Start here
If the user opened you (Claude Code, Codex, Antigravity or another agent) in this folder to **start a loop, pick up a project, or set up the kit**, follow [playbooks/start.md](./playbooks/start.md). It walks them through choosing the agents and the orchestrator, creating the project and running the intake. Don't change the kit's own files for that.

The rest of this file is for **changing the kit itself** (only when the user asks for that).

## 1. Project Overview
ai-loop-kit runs research projects as a cross-check loop between AI agents. Per project, an **orchestrator** agent plans the next agenda item, closes finished items, keeps SUMMARY.md and is the agent the user talks to; two **worker** agents take turns writing the item's report and auditing the other's (`ROLES=alternate`), worker A always writes (`ROLES=fixed`), or the user picks for each supervised item (`ROLES=ask`, the default for a code project created without `--roles`). Supported agents: Claude Code (`claude`), OpenAI Codex CLI (`codex`), Antigravity CLI (`agy`). The user answers questions in DECISIONS.md (directly or through the orchestrator) and signs off. Projects branch into follow-up questions within limits and stop at a definition of done set in each project's BRIEF.md.

Stack: bash (must stay compatible with macOS's bash 3.2), perl and standard Unix tools, git. Optional: Rex (sessions and status on the phone), launchd, ntfy, GitHub CLI. Python is used only by the test mocks.

The kit is the engine; each project is a separate git repo created from `template/` by `newloop`. Projects use the installed kit, so improving a prompt or script here changes every project from its next run.

## 2. Key Files
- `playbooks/` — instructions for the interactive agent: `start.md` (setup questions, create a project), `intake.md` (draft and approve the brief), `crosscheck.md` (one supervised item), `orchestrator.md` (talking with the user in the project session). Agent-neutral; `claude-commands/` are thin Claude Code wrappers around them.
- `bin/loop` — every runtime command: run (heartbeat), tick, once, start/stop/open/nudge, status/list, doctor, config (kit.env), set (project.env), build, review, review-intake, set-current, finish-item, commit, approve, reopen, digest, signoff, notify-test.
- `bin/newloop` — creates `$PROJECTS_DIR/<name>` from `template/` with the chosen team (`--orchestrator`, `--workers A,B`, `--roles`), optionally copying an existing folder into `sources/`; `git init`; private GitHub repo with `gh`.
- `lib/common.sh` — config loading (with fallbacks for older setting names), project.env reading and writing, logging, `with_timeout` (perl alarm: macOS has no `timeout`), ANSI stripping, optional ntfy notifications, quiet hours.
- `lib/agents.sh` — how each agent CLI is called headless in `read` mode (text answer, no file changes) and `write` mode (changes project files); the file-block answer format and `apply_file_blocks`; prompt embedding helpers.
- `lib/rex.sh` — Rex Program Status reporting (OSC 7501) and the per-project Rex session layout.
- `lib/watch.sh`, `lib/watch.pl` — `loop watch`, the live view. `run_step` and `code_checks` record the running step in `.loop/tmp/activity`; the view only reads project files.
- `lib/browser.mjs` — browser tests for code projects (`BROWSER_PAGE`, `BROWSER_SERVE`): drives headless Chrome over `--remote-debugging-pipe` with Node only. `code_checks` runs it after CHECK_CMD; the builder learns the test format from `prompts/_browser-tests.md`.
- `lib/code.sh` — code projects (`TYPE=code`): the app's worktree and branch per item, running `SETUP_CMD`/`CHECK_CMD`, the diff for the auditor, flagged files, and the guard that restores project.env and worktree/.git after agent runs.
- `prompts/` — step prompts (`code-*.md` and `_rules-code.md` replace the report ones in code projects). `{{NAME}}` placeholders are filled from `P_NAME` environment variables by `render` in bin/loop. `_rules.md` is prepended to every writing step; `_files-protocol.md` is appended for agents that answer in file blocks.
- `template/` — a project's starting files (BRIEF, ASSUMPTIONS, AGENDA, DECISIONS, SUMMARY, project.env, AGENTS/CLAUDE/GEMINI/CHANGELOG/README, `.claude/settings.json` for the orchestrator's allowed commands).
- `config/kit.env.example` — settings; `config/kit.env` is the local copy (git-ignored).
- `install.sh` — one-time setup.
- `tests/` — `smoke.sh` runs whole project cycles with `mock-agent` standing in for claude, codex, agy and rex.

## 3. Core Mechanics
- **State** lives in each project's files. `.loop/status` (draft → approved → active ⇄ paused → signoff → dormant), `.loop/current` (ITEM, REPORT, ROUND = audits done, VERDICT = last verdict, BUILDER = A or B), `.loop/parked/A-xxx` (item waiting on a decision, `WAITING=D-xxx`), `.loop/history.tsv` (planned / reviewed / closed / parked / resumed / failed / signoff), `.loop/notified`. Runtime-only files (lock, tmp, logs, `role-*.log` pane logs, `run.pid`, `wake`, notification queues, failure counter) are git-ignored.
- **One tick**: lock → `git pull --rebase` → if active: daily cap check → unpark items whose decision is answered → plan (orchestrator; picks the builder: A/B by turns) → work the item: builder drafts or revises → the other worker audits → … until PASS or MAX_ROUNDS → close (orchestrator) → summary every SUMMARY_EVERY closures (orchestrator) → convergence check. Then announce new decisions, commit, notify (if ntfy), push.
- **Heartbeat**: `loop run` ticks every TICK_MINUTES while the status is active, wakes early on `.loop/wake` (`loop nudge`, `loop start`, `loop set`), and reports the project's state to Rex (working / blocked: question for you / done / error / idle). `loop start` with `HEARTBEAT=rex` opens the Rex session `loop-<project>` (orchestrator pane, heartbeat pane, one log pane per worker); `launchd` and `terminal` are the alternatives.
- **Contracts between the script and the agents** are small files in `.loop/tmp/`: `next` (`ITEM:`/`REPORT:` or `NONE:`), `author-status` (`OK` / `BLOCKED D-xxx`), `summary-status` (`CONVERGED: yes|no`). Audit verdicts are parsed from the last `MUST_FIX:` and `VERDICT:` lines.
- **Agents** (`lib/agents.sh`): Claude runs `claude -p` with `--permission-mode acceptEdits`, file and web tools only and Bash explicitly denied (read mode: read-only tools). Codex runs `codex exec` in its sandbox (`workspace-write` for writing steps, `read-only` for audits). Antigravity runs `agy -p` (retried under a pseudo-terminal if it prints nothing; `AGY_CMD` replaces it), always with per-run permission rules from `agy_settings` passed as `--settings`: shell denied; no writes in read mode; when it builds code, writes only inside the project folder and not project.env or `.git`. Without rules agy's print mode runs commands and writes anywhere, so an agy without `--settings` is refused. In research writing steps it doesn't edit files: it answers with whole files between `<<<FILE: path>>>` markers, and `apply_file_blocks` writes only the files that step allows, refusing replacements that shrink key files to under half. In audits every agent gets its material inside the prompt; any file an agent changes during an audit is set aside with `git stash`.
- **Code projects** (`TYPE=code`, `REPO`, `BASE_BRANCH`, `SETUP_CMD`, `CHECK_CMD`): the loop's files stay in the project folder; the app is changed only in `worktree/` (git-ignored) on branch `loop/<project>-<item>`. The report becomes a change note. After each build the loop commits (hooks off) and runs `CHECK_CMD`, writing `reviews/a-012-r1-checks.md`; failed checks turn an auditor's PASS into REVISE. Agents must raise major changes as BLOCKING decisions, and `loop build` lists changed files that often need approval (`NEEDS_OK`). Only claude and codex can build. Supervised only: `start`, `run`, `tick` and `once` refuse. `loop pr` pushes and opens a PR; nothing merges. `CHECK_CMD` runs agent-written code unsandboxed: settle that before allowing unattended runs.
- **Safety**: no shell for unattended Claude steps; Codex is sandboxed to the project folder; project.env is parsed, never sourced; kit.env is sourced, so `loop config` rejects values with quotes, `$`, backticks or backslashes. Three consecutive failures pause the project.

## 4. Common Workflows
- Install: `./install.sh` · check: `bin/loop doctor`
- Test without AI calls: `bash tests/smoke.sh`
- Lint: `shellcheck -s bash -e SC1091,SC1003 bin/loop bin/newloop install.sh lib/*.sh tests/smoke.sh`
- Try a change on a real project without the heartbeat: `loop once <project>`
- After editing `claude-commands/`, re-run `./install.sh` to reinstall them.

## 5. Housekeeping Rule for All AI Agents
> **Always read `CHANGELOG.md` before making changes, and always append a dated entry (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) to `CHANGELOG.md` specifying which agent and model you are, what changes you made, and why.**

Also: keep scripts bash 3.2 compatible (no associative arrays, `mapfile`, `${var,,}`, `sed -i`; expand possibly-empty arrays as `${a[@]+"${a[@]}"}`), and run `tests/smoke.sh` after changing `bin/`, `lib/`, prompts' contracts or `tests/`.

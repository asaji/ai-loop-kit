# Changelog — ai-loop-kit

This file records dated architectural decisions, bug fixes, and changes for both human developers and AI coding agents (Antigravity, Claude Code, OpenAI Codex, etc.).

> **Instruction for AI Agents:** Whenever you modify this repository, append a new dated section (`## YYYY-MM-DD — [Agent / Model Name] — Summary`) at the top of the log below documenting which agent/model made the changes, what changed, and why.

## 2026-12-30 — Claude Code (Opus 5.5) — Code items may be findings-only
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.5
- `bin/loop`: `loop review` no longer refuses a code item whose branch has no code changes. It logs that it is auditing the change note as a findings-only item and tells the auditor so: check the note's claims against the code, and treat a missing code change the item needed as NOT MET and MUST-FIX.
- `playbooks/crosscheck-code.md`: says so in the audit step.
- `tests/mock_agent.py` (`MOCK_NO_CODE`), `tests/smoke.sh`: a findings-only item is built with no code changes and audited.
- Why: in the drsaji-com project, A-003 is an SEO, speed and accessibility audit that by its brief changes no code, and the review step refused to audit it.

## 2026-12-28 — Claude Code (Opus 5.5) — Paths that work on two Macs with different user names
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.5
- `lib/common.sh`: `expand_home` and `home_path`. `PROJECTS_DIR`, `GIT_DATA_DIR` and `EXPORT_DIR` in kit.env may start with `~/`; `loop config` writes paths in the home folder that way.
- `bin/loop`: `REPO` in project.env may start with `~/`. `bin/newloop` writes it that way, writes the kit path in a new project's AGENTS.md as `~/...`, and the loop command there as `"$HOME/.../bin/loop"` (template placeholder `{{KIT_LOOP}}`).
- `lib/code.sh`: a `worktree/` made where the app lived at another path is relinked with `git worktree repair` before use.
- `tests/smoke.sh`: a code project made with its app in the home folder gets `~` paths, and `loop status` finds the app.
- Why: the user keeps `~/aidrive` in step between two Macs whose home folders are `/Users/asaji` and `/Users/asajim1`. Absolute paths written on one Mac (kit.env, project.env, AGENTS.md) left every project unfindable on the other.

## 2026-12-26 — Claude Code (Opus 5.6) — Browser tests no longer wait for requests of a page they left
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- `lib/browser.mjs`: when the main page navigates, requests that belong to the previous page no longer count as loading. Chrome doesn't always report their end, so every later step waited the full 5 seconds and a longer test could pass its 30-second limit.
- No new test: the stall depends on timing in Chrome (a favicon still loading when the test moves on). Checked by repeating a real test that stalled: 0 of 24 runs timed out with the fix.
- Why: a listings test in the asaji-me project failed now and then, also on its main branch, and a failed check fails the audit round.

## 2026-12-24 — Claude Code (Opus 5.6) — Structured setup interview; choose where a project and its git repo go
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- `playbooks/start.md` is now a fixed interview: new or existing, goal (free text), locations, material or app, team, then a summary to confirm before anything is created. Each question has options plus free text, asked with the agent's own question tool or as a numbered list. Existing projects get options that fit their status.
- `newloop`: `--in`, `--git-data` and `--github` set the project folder, the git data folder and the GitHub repo for one project. Before, these were kit-wide only.
- Projects outside `PROJECTS_DIR` are kept in `config/projects.list` (git-ignored), so names work everywhere. `loop list` also shows type and folder. A name can be used only once.
- The user's goal is saved in `sources/setup-notes.md`, and the intake starts from it.
- `tests/smoke.sh`: a project in another folder, its git data, and refused locations.
- Why: the user found the free-text start too loose and wants to be asked where the folder and the repo go.

## 2026-12-24 — Claude Code (Opus 5.6) — Antigravity falls back to Claude at Gemini's usage limit
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- New kit setting `AGY_FALLBACK_MODEL`, on by default (`claude-opus-5-5-high`), also for existing kit.env files. When an Antigravity step fails with a usage limit, `agent_exec` runs it once more on that model, which draws on Antigravity's separate Claude/GPT pool. The next step tries Gemini first again. Blank turns it off.
- The model that did the work is named in audits, commits, later prompts and a `fallback` line in the history; `loop usage` counts it separately.
- If the fallback fails too, the outcome stays "usage limit", so the project waits and isn't paused.
- Not used when the main model is already in the same pool, or with a custom `AGY_CMD`.
- `tests/smoke.sh`: auditing and writing on the fallback, a failing fallback, and turning it off.
- Why: the user asked for it as the default. Known trade-off: with Claude Code as the other worker, Claude then audits Claude.

## 2026-12-22 — Claude Code (Opus 5.6) — Docs for newcomers; Codex can write research reports
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- **README rewritten as a starter guide**: what it's for (research, apps, writing) and not for, five steps to get started with links to the agent CLIs, where results are. The kit is cloned to `~/ai-loop-kit`, apart from the projects folder. Details moved to the new `docs/REFERENCE.md`.
- **Fixed: Codex refused to write research reports.** The house rules forbade shell commands, which is the only way Codex reads and writes files. The rules now allow exactly that; its sandbox still limits it to the project folder. The stand-in Codex in the tests now fails if the prompt forbids the shell.
- Codex steps no longer load the user's connected apps or plugins (`--disable apps --disable plugins`), like Claude and Antigravity steps.
- `install.sh` sets the default team from the agents that are installed.
- `playbooks/start.md`: covers writing projects and brand-new apps.
- Added the MIT license, chosen by the user.
- Why: the user wants others to be able to pick this up easily. The Codex bug showed up when trying a writing project with the real CLIs.

## 2026-12-22 — Claude Code (Opus 5.6) — Fix before audit, "done when" lists, leaner runs, usage limits; projects in iCloud
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- **Failed checks are fixed before the audit** (apps): the builder gets the output and up to `CHECK_FIXES` attempts (default 2). It isn't asked when the checks couldn't run on this machine. The auditor sees the first failure too. New `prompts/code-fix.md`.
- **"Done when" list per item**: the planner writes 2–5 checkable points; supervised items need `loop set-current --done-when`, and `loop done-when` shows or replaces them. The auditor judges each one with evidence, and an unmet one fails the round. Builders can't change the list.
- **Unattended Claude runs load only their file and web tools**, and none of the user's connectors. Antigravity runs deny connectors too.
- **Structured answers**: all three CLIs run in JSON mode and audits come back as data against a schema (`lib/answer.pl`, `lib/audit.pl`). A usage limit no longer counts as a failed run; a signed-out agent pauses the project at once with a clear message. `loop usage` and `loop status` show tokens per agent.
- **Projects in a synced folder**: new `GIT_DATA_DIR` keeps each project's git data elsewhere, and the app copy in `worktree/` is excluded from iCloud. `loop doctor` warns only when git data itself is synced. `newloop` adds the GitHub remote itself, because `gh repo create --source` may not accept such a folder.
- `tests/smoke.sh`: covers all of this, answers in each CLI's JSON format, and uses a projects folder with a space in its name.
- Tested with the real CLIs on throwaway apps: each agent building and auditing, and the fix step with Claude Code and Antigravity (Codex passed its checks first time, so its fix step is only covered by the smoke test).
- Why: the official Claude Code, Codex and Antigravity docs recommend these and the kit lacked them; the user wants loop projects inside the iCloud AI Projects folder.

## 2026-12-22 — Claude Code (Opus 5.6) — Docs brought up to date
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- README: covers apps as well as research, the current Rex layout, the building mode, a browser tests section, the settings for apps, new commands and troubleshooting. AGENTS.md: corrected "only claude and codex can build", added the new settings, commands and test parts. The project template, `newloop --help`, `playbooks/start.md` and `config/kit.env.example` match.
- Why: the user asked for the docs to be updated; several still described the kit as it was before code projects.

## 2026-12-22 — Claude Code (Opus 5.6) — The orchestrator asks for the building mode; browser tests
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- `playbooks/crosscheck-code.md`: before the first item of a conversation the orchestrator interviews the user about the building mode (take turns, one builds, ask every item) and the two workers, and applies the answer. `start.md` asks the same at setup.
- New `ROLES=ask`: `loop set-current` refuses to start an item until the user has picked a builder. It is the default for code projects created without `--roles`. Unattended runs can't ask, so they alternate.
- `loop status` has a Mode line that says in plain words who builds next.
- **Browser tests** for code projects: with `BROWSER_PAGE` set (and `BROWSER_SERVE` for an app with a server), the loop opens the app in real headless Chrome after every build, at desktop and phone size, and fails the round on console errors, failed loads, a blank page, or a failing test in the app's `browser-tests/*.test.mjs`, which the builder writes. Screenshots go to `.loop/tmp/browser/`. New `lib/browser.mjs` (Node 20+ and Chrome, no packages), `prompts/_browser-tests.md`, `loop browser`, `CHROME_BIN`; `loop doctor` and `loop status` show it. A missing Chrome or Node fails the round instead of skipping. If something already runs on the test port, it fails rather than test the wrong copy.
- `tests/smoke.sh`: `ROLES=ask` and the Mode line; a new `browser` part with real Chrome (skipped with a message where Chrome or Node is missing).
- Why: the user wants to be asked how things are built. In their first code project, several problems were only found by opening the page by hand.

## 2026-12-22 — Claude Code (Opus 5.6) — Live view of the agents (`loop watch`)
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- `loop watch`: an animated view of the orchestrator and both workers: who is building, auditing or revising, the checks, each round's result, and questions waiting for the user. `--pane` opens it beside the current Rex pane, `--once` prints one picture, `--demo` plays a made-up item. New `lib/watch.sh` and `lib/watch.pl` (perl, no new dependency).
- Each step records itself in `.loop/tmp/activity` while it runs; the view only reads files. A step whose loop process has died isn't shown as running.
- The project's Rex session (`loop open`, `loop start`) now includes the live view, and code projects no longer get a heartbeat pane, which could only show an error.
- The code playbook opens the live view at the start of an item; the orchestrator playbook opens it on request.
- `tests/smoke.sh`: the view during an audit and a revision, after a step, after a crash, in a real pseudo-terminal, and opening in Rex.
- Why: the user wants to see what is happening and which agents are involved while talking to the orchestrator.

## 2026-12-22 — Claude Code (Opus 5.6) — Antigravity can build code; its runs are now restricted
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- Antigravity can be a builder in code projects, not only an auditor. It edits files itself, inside the project folder only (`agent_builds_code`, `agy_settings` in `lib/agents.sh`). Research projects still use file blocks.
- Security fix: every Antigravity run, audits included, now gets permission rules through `--settings` (no shell; no writes unless it is building). Without them agy 1.6.2 ran a shell command and wrote outside the project folder in print mode without asking. The user's own agy settings are not changed.
- An agy without `--settings` is refused with a message to update it, and `loop doctor` warns about it. A run that agy stops because of a denied action fails instead of being retried. A custom `AGY_CMD` can still only audit code, and isn't restricted.
- Existing code projects with `ROLES=alternate` and Antigravity as a worker will now alternate builders; `ROLES=fixed` keeps worker A as the builder.
- `tests/smoke.sh`: Antigravity building, revising and auditing, its rules, an old agy, and a denied run.
- Why: the user ran a real code project and found that Antigravity could only audit.

## 2026-12-22 — Claude Code (Opus 5.6) — Builders reread the item before every revision
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- `prompts/code-revise.md` and `prompts/author-revise.md` now tell the builder to read the whole item in AGENDA.md again, treat every point not done yet like an audit finding, and answer each one in the response file.
- `bin/loop`: an agent that gets its material in the prompt (Antigravity) now also gets AGENDA.md when it revises a report. Before, it only had it for the first draft.
- Playbooks: the orchestrator adds findings from its own checks to the item before the next build; `--note` stays for the user's own direction.
- `tests/smoke.sh`: a check for code revisions and one for Antigravity revising a report; both fail on the old version.
- Why: in a real code project, findings the orchestrator added to the item between rounds were skipped twice, because the revision step only mentioned the audit. Each time it cost an audit round.

## 2026-12-21 — Claude Code (Opus 5.6) — Code projects, stage 1 (supervised)
- **Agent / Tool:** Claude Code
- **Model:** Claude Opus 5.6
- New project type for changing an existing app: `newloop --type code --repo <app> --check "<tests>"`. One worker builds on a branch in a private git worktree, the loop commits and runs the check command, the other worker audits the diff. An item can't pass while its checks fail. New `lib/code.sh`, `prompts/_rules-code.md`, `code-draft.md`, `code-revise.md`, `code-review.md`, `playbooks/crosscheck-code.md`, and `loop pr` (pushes and opens a PR; never merges).
- Major decisions (dependencies, data, login, architecture, deployment, weakened tests, scope) must go to the user through the orchestrator; the auditor treats unapproved ones as must-fix, and `loop build` lists changed files that often involve one.
- Direction given with `loop build --note` is saved per round and shown to the auditor, so it can tell what the user approved (a real run showed the auditor could not).
- Supervised only: unattended commands refuse code projects. The check command runs agent-written code without a sandbox, which needs a decision before unattended runs are allowed.
- Tested for real on throwaway apps: Claude and Codex each building and auditing, one revision round each way, and an Antigravity audit. `loop pr` has only run against a stand-in `gh`.
- README now says where projects are created.
- Fixed: a failed `codex exec` (signed out, timed out) was treated as success, so a failed revision could go unnoticed. Found in a real run.
- `tests/smoke.sh` runs its four parts in parallel, each in its own temporary folder; `smoke.sh code` runs one part.
- Why: the user wants models to cross-check each other when building apps, not only on research, and to be asked about major changes.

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

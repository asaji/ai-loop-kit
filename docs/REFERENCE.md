# Reference

Everything beyond the basics. New here? Start with the [README](../README.md).

- [Building apps](#building-apps-code-projects) · [Browser tests](#browser-tests)
- [Commands](#commands) · [Settings](#settings) · [Where projects go](#where-projects-go)
- [The agents](#the-agents) · [When does it stop?](#when-does-it-stop) · [Safety](#safety)
- [Troubleshooting](#troubleshooting) · [Repository structure](#repository-structure)

## Building apps (code projects)

The same structure can check changes to an existing app: one agent builds, the other audits the code, and you decide.

```bash
newloop my-app-loop --type code --repo ~/path/to/my-app --check "npm test" --setup "npm ci"
```

Or say "start a loop" and tell the agent it's for an app. The app needs to be a git repo with at least one commit.

Before the first item, the orchestrator asks for your **building mode** (take turns, one builds and the other audits, or ask you every item) and which two agents to use. Then, for each item:
- The loop makes a branch and a private copy of the app (a git worktree). Your own checkout isn't touched.
- The orchestrator writes a short **"done when"** list and shows it to you.
- The builder (one of your two workers) makes the change. The loop commits it and runs your check command. If the checks fail, the builder gets up to two attempts to fix that before the audit (`CHECK_FIXES`).
- The other worker audits the diff and checks every "done when" point. **An item passes only if the audit passes, every point the auditor can judge is met, and the checks don't fail.** Points it can't judge are marked "can't tell" for you to check.
- **Major decisions come to you** through the orchestrator: new dependencies, database changes, login or personal data, architecture, deployment, weakened tests.
- For an app with a web page, it can also run [browser tests](#browser-tests).
- When it's done, you can have it open a pull request (`loop pr`). It never merges.

New items start from your main branch, so merge an item before starting one that builds on it.

### Browser tests
The loop can open your app in real headless Chrome after every build, at desktop and phone size. The round fails on console errors, files that don't load, a blank page, or a failing test in the app's `browser-tests/` folder, which the builder writes. Your app needs no extra packages. Turn it on by asking the orchestrator, or:

```bash
loop set <project> BROWSER_PAGE=web/index.html        # a page that opens as a file
loop set <project> BROWSER_PAGE=http://localhost:4173/ BROWSER_SERVE="npm run dev -- --port 4173"
```

- Use a port that your own copy of the app doesn't use. If something is already running there, the round fails instead of testing the wrong copy.
- `loop browser <project>` runs the tests by hand. Screenshots are in the project's `.loop/tmp/browser/`.
- `loop set <project> BROWSER_PAGE=` turns it off.
- To allow a harmless error everywhere, add part of its text as a line in the app's `browser-tests/ignore.txt`.
- Tests you already have (Playwright, for example) belong in `CHECK_CMD`. The two work together.

### Limits
Code projects are supervised only for now (`loop start` refuses them). The check, setup and server commands and the browser tests run on your machine with your normal permissions, **not in a sandbox**, on code the agents just wrote. Use them only on apps where that's acceptable, and keep real credentials out of the environment you run the loop from.

## Commands

| | |
|---|---|
| `loop list` · `loop status <project>` | All projects · where one stands (team, building mode, current item, questions) |
| `loop start <project>` | Run it (Rex: opens its session with the heartbeat). Research only |
| `loop stop <project>` | Pause |
| `loop watch <project>` | Animated live view: who is building, auditing or revising, and how each round went. `--pane` opens it beside your Rex pane; `--demo` plays an example |
| `loop usage <project>` | Tokens used, per agent and per item |
| `loop open <project>` | Open its Rex session without starting it |
| `loop nudge <project>` | Run now instead of at the next tick (after you answer a question) |
| `loop once <project>` | One full item now, in this terminal. Research only |
| `loop browser <project>` | Apps: run the browser tests now |
| `loop pr <project> A-012 "Title"` | Apps: push an item's branch and open a pull request |
| `loop set <project> KEY=value` | Change the team or limits (project.env), e.g. `WORKER_B=codex` |
| `loop config KEY=value` | Change kit settings (config/kit.env), e.g. `HEARTBEAT=launchd` |
| `loop doctor` | What's installed, configured and missing |
| `loop signoff <project>` | Accept the result: copy the final summary and outputs to `EXPORT_DIR` |
| `loop reopen <project>` | Wake a finished project to add questions |

Supervised steps the orchestrator uses: `approve`, `review-intake`, `set-current`, `done-when`, `build`, `review`, `finish-item`, `commit`. `newloop <name> --orchestrator claude --workers claude,agy [--from <folder>]` creates a project without the conversation; `newloop --help` shows the options for apps.

Where a single project goes: `--in <folder>` (default `PROJECTS_DIR`), `--git-data <folder>` or `--git-data inside` (default `GIT_DATA_DIR`), `--github [owner/]name` or `--no-github`. Projects outside `PROJECTS_DIR` are remembered in `config/projects.list`, so their names work in every command. If you move one, change its line there.

## Settings

- **Per project** (`project.env`, or `loop set`): `ORCHESTRATOR`, `WORKER_A`, `WORKER_B` (`claude` / `codex` / `agy`), `ROLES` (`alternate` / `fixed` / `ask`), `AUTONOMY` (propose / scoped / open), `MAX_ROUNDS` (3), `MAX_ITEMS_PER_DAY` (6), `MAX_DEPTH` (2), `SUMMARY_EVERY` (3), `TICK_MINUTES` (30).
- **Per app project**, also: `BASE_BRANCH`, `CHECK_CMD` (tests, after every build), `SETUP_CMD` (installs what a fresh copy needs), `CHECK_TIMEOUT_SEC` (900; for the check command and the browser tests, each), `CHECK_FIXES` (2; attempts to fix failed checks before the audit, 0 = none), `BROWSER_PAGE`, `BROWSER_SERVE`.
- **Kit-wide** (`config/kit.env`, or `loop config`): projects folder (`PROJECTS_DIR`) and where their git data goes (`GIT_DATA_DIR`), default team, `HEARTBEAT` (`rex` / `launchd` / `terminal`), models and labels per agent, time limits, `NOTIFY` (`none` / `ntfy`) with quiet hours and digests, GitHub behaviour, `EXPORT_DIR`, `CHROME_BIN` (if Chrome isn't found by itself).

### What keeps it running
- **rex** (default): the heartbeat runs in the project's Rex session; closing the Rex app doesn't stop it. After the computer restarts, run `loop start <project>` again.
- **launchd** (macOS): a background job that survives restarts; no session (you can still `loop open` one to talk to the orchestrator).
- **terminal**: `loop start` runs the heartbeat in the terminal you're in; keep it open (works anywhere, e.g. under tmux).

Whichever you pick, the machine must stay awake (e.g. Amphetamine or `sudo pmset -c sleep 0` on a Mac) and, for launchd, logged in.

## Where projects go
The kit folder is only where you start. Each project gets its own folder and git repo in `PROJECTS_DIR` (default `~/ai-projects/<name>`).

To keep projects in iCloud Drive or another synced folder, keep git's own data out of it, because syncing that can corrupt it:

```bash
loop config PROJECTS_DIR="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Loops" GIT_DATA_DIR="$HOME/GitRepos"
```

Each new project's git data then goes to `GIT_DATA_DIR/<name>-loop.git`. In iCloud, an app project's private copy of the app (`worktree/`) is marked so that it isn't uploaded. With a synced folder, use the `rex` or `terminal` heartbeat: macOS may stop launchd jobs from reading it.

## The agents

| | Writing steps | Audits |
|---|---|---|
| **Claude Code** (`claude -p`) | edits files in the project; file and web tools only: no shell, none of your connectors (mail, drive, …) | read-only tools, no connectors |
| **Codex** (`codex exec`) | sandboxed to the project folder (`workspace-write`), no connected apps or plugins | `read-only` sandbox, no connected apps or plugins |
| **Antigravity** (`agy -p`) | code projects: edits files in the project folder only, shell denied. Research: answers with whole files between markers and the loop writes only the files that step may change | can't change files or run commands |

Every auditor gets its material inside the prompt, and anything an agent changes during an audit is set aside with `git stash`. Pin models with `loop config CLAUDE_MODEL=…`, `CODEX_MODEL=…`, `AGY_MODEL_ARGS="--model …"` (`agy models` lists them), and name them in reports with `CLAUDE_LABEL`, `CODEX_LABEL`, `AGY_LABEL`.

**When Gemini hits its usage limit**, the step runs on `AGY_FALLBACK_MODEL` instead (default `claude-opus-5-5-high`), because Antigravity counts Claude and GPT models in a separate pool. Every step tries Gemini first, so it goes back by itself. Audits, commits and `loop status` name the model that did the work, and `loop usage` counts it separately. If the fallback can't run either, the loop waits as before. If your other worker is Claude Code, Claude then checks Claude's work, which is a weaker cross-check; to wait for Gemini instead: `loop config AGY_FALLBACK_MODEL=`. It isn't used when `AGY_MODEL_ARGS` already picks a model from the same pool, or with a custom `AGY_CMD`.

## When does it stop?

- An **item** closes when the audit has no must-fix findings and no unmet "done when" point, or after `MAX_ROUNDS` audits (leftover disagreements become a BLOCKING question for you).
- The **project** reaches "ready for sign-off" when the planner finds nothing eligible left, or the summary judges every point of BRIEF.md's definition of done met (or waiting only on you).
- **Guard rails:** daily item cap, follow-up depth cap, a 40-minute limit per writing step and 20 per audit, a lock so runs never overlap, and an automatic pause after 3 failed runs in a row, or at once if an agent needs you to sign in. A usage limit doesn't count as a failure: Antigravity switches to its fallback model for that step; otherwise the loop waits and tries again at the next run.

## Safety

- Unattended Claude steps can't run shell commands; Codex runs in its sandbox; Antigravity gets permission rules for each run (no shell; writes only inside the project folder when it builds code, none otherwise), without changing your own agy settings. This needs an agy with `--settings`; a custom `AGY_CMD` is not limited this way. project.env is parsed, never executed, and `loop config` refuses values that could run code.
- `ASSUMPTIONS.md` is yours: the agents change a value only to apply a decision you answered, and cite it.
- Every number in a report must carry a source, an assumption id or an [estimate] label; auditors reject unlabelled figures.
- Keep personal or confidential information about identifiable people (patients, clients, employees) out of projects: everything passes through cloud AI services and, if you use them, GitHub and ntfy.
- Runs use your agents' plan limits. `loop usage <project>` shows the tokens per agent; lower `MAX_ITEMS_PER_DAY` if you hit the limits.

## Troubleshooting

- **`loop doctor`** first: it shows which agents, Rex, Chrome, settings and PATH entries are missing.
- **Antigravity returns nothing.** agy's print mode has known issues when its output isn't a terminal; the loop retries once inside a pseudo-terminal. Check `.loop/tmp/*.out.err` in the project, update agy, or set `AGY_CMD`. If agy rejects `--print-timeout`, clear it: `loop config AGY_EXTRA_ARGS=`.
- **"No --settings option".** Your Antigravity CLI is too old for the loop to limit what it may change: `agy update`.
- **"Ask the user who builds".** The project is set to ask for every item (`ROLES=ask`). Tell the orchestrator who builds, or pick a mode: `loop set <project> ROLES=alternate`.
- **Browser tests fail before they start.** The checks file in `reviews/` says why: Chrome or Node not found, a page that doesn't exist yet, or a port already in use.
- **"Waiting: … reached its usage limit".** Nothing is broken: research tries again at the next run; for an app, run the step again later or switch that worker.
- **"Needs you to sign in again".** Open that agent once, sign in, then `loop start <project>` (research) or run the step again (apps).
- **"Say when it is done".** `loop set-current` needs at least one `--done-when "…"` point. The orchestrator writes them; you can change them with `loop done-when`.
- **"Paused after 3 failed runs".** Read `.loop/loop.log` and the `.loop/tmp/*.err` files, fix the cause, then `loop start <project>`.
- **Nothing happens.** `loop status` shows whether a heartbeat is running. With launchd: `launchctl print gui/$(id -u)/com.ailoop.<project>` and `.loop/launchd.log`.
- **git pull failed.** Usually a GitHub sign-in or network problem, or an edit on GitHub that conflicts with local work. Fix it in the project folder; the loop resumes on its own.

## Repository structure
```
ai-loop-kit/
├── AGENTS.md                 # for AI agents: section 0 = start a loop; the rest = changing the kit
├── CLAUDE.md · GEMINI.md     # pointers to AGENTS.md for Claude Code and Antigravity
├── CHANGELOG.md              # dated log of changes to the kit
├── README.md                 # start here
├── LICENSE                   # MIT
├── docs/REFERENCE.md         # this file
├── install.sh                # one-time setup
├── playbooks/                # what the interactive agent follows
│   ├── start.md              #   setup questions, create a project
│   ├── intake.md             #   draft and approve the brief
│   ├── orchestrator.md       #   talking with you in the project session
│   ├── crosscheck.md         #   one supervised item
│   └── crosscheck-code.md    #   one supervised change to an app
├── bin/
│   ├── loop                  # run and manage projects
│   └── newloop               # create a project from the template
├── lib/
│   ├── common.sh             # settings, logging, notifications (bash 3.2 compatible)
│   ├── agents.sh             # how claude / codex / agy are called
│   ├── answer.pl · audit.pl  # read the agents' JSON answers; write the audit file
│   ├── usage.sh              # tokens per step; usage limits and sign-in problems
│   ├── rex.sh                # Rex status and session layout
│   ├── browser.mjs           # browser tests in headless Chrome (loop browser)
│   ├── watch.sh · watch.pl   # the live view (loop watch)
│   └── code.sh               # code projects: worktree, checks, diff
├── config/kit.env.example    # kit settings (install.sh makes config/kit.env)
├── prompts/                  # what the agents are told at each step
├── claude-commands/          # /loop-setup, /intake, /crosscheck for Claude Code
├── template/                 # files every new project starts with
└── tests/                    # smoke test with stand-in agents and Rex, real Chrome
```

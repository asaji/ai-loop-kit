# ai-loop-kit

A research loop in which AI agents check each other's work while you do other things. An **orchestrator** agent plans the work and is the one you talk to; two **worker** agents take turns writing a report and auditing the other's; you make the decisions. Works with **Claude Code**, **OpenAI Codex CLI** and **Antigravity CLI** (Gemini), in any combination, and runs in a [Rex](https://www.superlogical.com/rex) session you can check from your phone.

```
            BRIEF.md  (your question, scope, definition of done)
                │
   ┌────────────▼─────────────┐
   │ orchestrator: plan next  │◄─────────────────────────────────┐
   └────────────┬─────────────┘                                  │
                ▼                                                │
   worker A writes ──► worker B audits ──► A responds point by   │
          ▲                  │             point and revises     │
          └──── REVISE ──────┘             (max 3 rounds)        │
                             │ PASS                              │
                             ▼                                   │
   orchestrator closes it: follow-up questions → AGENDA.md ──────┘
   next item: B writes, A audits (roles alternate)
   every 3 items: SUMMARY.md rewritten
   questions for you → DECISIONS.md → "waiting on you" in Rex
   definition of done met → "ready for sign-off"
```

Each project is its own git repo. Every step is a commit, so you can see exactly what each auditor flagged and what changed, and roll back anything.

## Quick start

You need macOS or Linux with git and perl, and at least one agent CLI, signed in once interactively: `claude`, `codex` or `agy`. Two *different* agents cross-check best. Rex is optional but recommended.

```bash
git clone https://github.com/asaji/ai-loop-kit ~/ai-projects/ai-loop-kit
cd ~/ai-projects/ai-loop-kit
claude        # or: codex, or: agy
```

Then say **"start a loop"**. The agent (following [playbooks/start.md](playbooks/start.md)) checks your setup and runs the installer, then asks:

- the project's name, and an optional folder of existing material to start from;
- which two agents should be the **workers**;
- which agent should be the **orchestrator** (default: the one you opened);
- your **building mode**: the workers take turns (`alternate`), one builds and the other audits (`fixed`), or you pick for each item (`ask`);
- the first time only: what keeps it running (**Rex**, launchd or a terminal), whether you want **phone alerts** (ntfy; off by default), an export folder for finished results, and specific models if you want them.

It creates the project, drafts the brief with you (the **intake**: main question, definition of done, assumptions, first agenda items), has a worker audit that setup, and asks you to approve it. Then `loop start <name>` opens the project's Rex session:

```
┌──────────────────────────────┬──────────────────────┐
│ orchestrator                 │ worker A (log)       │
│ (talk to the loop here)      ├──────────────────────┤
├──────────────────────────────┤ worker B (log)       │
│ heartbeat (runs every 30 min)│                      │
└──────────────────────────────┴──────────────────────┘
```

Open it from the Rex app on your Mac or iPhone. When a question blocks an item, the heartbeat shows **waiting on you** in Rex.

### Where projects go
The kit folder is only where you start. Each project gets its own folder and git repo in `PROJECTS_DIR` (default `~/ai-projects/<name>`).

## Building apps (code projects)

The same structure can check changes to an existing app: one agent builds, the other audits the code, and you decide.

```bash
newloop my-app-loop --type code --repo ~/path/to/my-app --check "npm test" --setup "npm ci"
```

Or say "start a loop" and tell the agent it's for an app. For each item:
- The loop makes a branch and a private copy of the app (a git worktree). Your own checkout isn't touched.
- The builder (one of your two workers) makes the change. The loop commits it and runs your check command.
- The other worker audits the diff. **An item passes only if the audit passes and the checks don't fail.**
- **Major decisions come to you** through the orchestrator: new dependencies, database changes, login or personal data, architecture, deployment, weakened tests.
- For an app with a web page, turn on **browser tests** and the loop opens it in real headless Chrome after every build, at desktop and phone size. The round fails on console errors, files that don't load, a blank page, or a failing test that the builder wrote in the app's `browser-tests/` folder. You also get screenshots. It needs Chrome and Node 20, and no packages in your app: `loop set <project> BROWSER_PAGE=web/index.html`, or a `http://localhost:PORT/` address plus `BROWSER_SERVE="<command that starts it>"`.
- When it's done, you can have it open a pull request (`loop pr`). It never merges.

Code projects are supervised only for now (`loop start` refuses them). The check, setup and server commands and the browser tests run on your machine with your normal permissions, **not in a sandbox**, on code the agents just wrote. Use them only on apps where that's acceptable, and keep real credentials out of the environment you run the loop from.

## Talking to the loop

The orchestrator pane runs your orchestrator agent in the project folder; the project's AGENTS.md tells it its job ([playbooks/orchestrator.md](playbooks/orchestrator.md)). Ask it things like:

- "Where are we?" · "What did we find about X?"
- "Answer D-004: use 4 days." (it writes your answer into DECISIONS.md and nudges the heartbeat)
- "Drop the payer-mix question; make turnover time the top priority."
- "Make Codex worker B." · "Pause." · "Resume."
- "Run the next item with me watching." (one supervised item: [playbooks/crosscheck.md](playbooks/crosscheck.md))

You can also open any agent in a project folder yourself; whichever you open acts as the orchestrator.

## Commands

| | |
|---|---|
| `loop list` · `loop status <project>` | All projects · where one stands (team, current item, questions) |
| `loop start <project>` | Run it (Rex: opens its session with the heartbeat) |
| `loop stop <project>` | Pause |
| `loop watch <project>` | Animated live view: who is building, auditing or revising, and how each round went. `--pane` opens it beside your Rex pane; `--demo` plays an example |
| `loop open <project>` | Open its Rex session without starting it |
| `loop nudge <project>` | Run now instead of at the next tick (after you answer a question) |
| `loop once <project>` | One full item now, in this terminal |
| `loop set <project> KEY=value` | Change the team or limits (project.env), e.g. `WORKER_B=codex` |
| `loop config KEY=value` | Change kit settings (config/kit.env), e.g. `HEARTBEAT=launchd` |
| `loop doctor` | What's installed, configured and missing |
| `loop signoff <project>` | Accept the result: copy the final summary and outputs to `EXPORT_DIR` |
| `loop reopen <project>` | Wake a finished project to add questions |

Supervised steps the orchestrator uses: `approve`, `review-intake`, `set-current`, `build`, `review`, `finish-item`, `pr`, `commit`. `newloop <name> --orchestrator claude --workers claude,agy [--from <folder>]` creates a project without the conversation.

## Answering questions

Questions land in `DECISIONS.md`:
- **[BLOCKING]** pauses that one item (others keep going) and shows as *waiting on you* in Rex (plus an ntfy push if you turned that on).
- **[CAN-WAIT]** doesn't stop anything: until you answer, the loop uses the stated default and marks that work [provisional].

Answer through the orchestrator, or type after `- Answer:` yourself (on the Mac, or in the GitHub app if the project has a GitHub repo: the loop pulls before every run).

## Settings

- **Per project** (`project.env`, or `loop set`): `ORCHESTRATOR`, `WORKER_A`, `WORKER_B` (`claude` / `codex` / `agy`), `ROLES` (`alternate` / `fixed` / `ask`), `AUTONOMY` (propose / scoped / open), `MAX_ROUNDS` (3), `MAX_ITEMS_PER_DAY` (6), `MAX_DEPTH` (2), `SUMMARY_EVERY` (3), `TICK_MINUTES` (30).
- **Kit-wide** (`config/kit.env`, or `loop config`): projects folder, default team, `HEARTBEAT` (`rex` / `launchd` / `terminal`), models and labels per agent, time limits, `NOTIFY` (`none` / `ntfy`) with quiet hours and digests, GitHub behaviour, `EXPORT_DIR`.

### What keeps it running
- **rex** (default): the heartbeat runs in the project's Rex session; closing the Rex app doesn't stop it. After the computer restarts, run `loop start <project>` again.
- **launchd** (macOS): a background job that survives restarts; no session (you can still `loop open` one to talk to the orchestrator).
- **terminal**: `loop start` runs the heartbeat in the terminal you're in; keep it open (works anywhere, e.g. under tmux).

Whichever you pick, the machine must stay awake (e.g. Amphetamine or `sudo pmset -c sleep 0` on a Mac) and, for launchd, logged in.

## The agents

| | Writing steps | Audits |
|---|---|---|
| **Claude Code** (`claude -p`) | edits files in the project; file and web tools only, shell denied | read-only tools |
| **Codex** (`codex exec`) | sandboxed to the project folder (`workspace-write`) | `read-only` sandbox |
| **Antigravity** (`agy -p`) | code projects: edits files in the project folder only, shell denied. Research: answers with whole files between markers and the loop writes only the files that step may change | can't change files or run commands |

Every auditor gets its material inside the prompt, and anything an agent changes during an audit is set aside with `git stash`. Pin models with `loop config CLAUDE_MODEL=…`, `CODEX_MODEL=…`, `AGY_MODEL_ARGS="--model …"` (`agy models` lists them), and name them in reports with `CLAUDE_LABEL`, `CODEX_LABEL`, `AGY_LABEL`.

## When does it stop?

- An **item** closes when the audit has no must-fix findings, or after `MAX_ROUNDS` audits (leftover disagreements become a BLOCKING question for you).
- The **project** reaches "ready for sign-off" when the planner finds nothing eligible left, or the summary judges every point of BRIEF.md's definition of done met (or waiting only on you).
- **Guard rails:** daily item cap, follow-up depth cap, a 40-minute limit per writing step and 20 per audit, a lock so runs never overlap, and an automatic pause after 3 failed runs in a row.

## Safety

- Unattended Claude steps can't run shell commands; Codex runs in its sandbox; Antigravity gets permission rules for each run (no shell; writes only inside the project folder when it builds code, none otherwise), without changing your own agy settings. This needs an agy with `--settings`; a custom `AGY_CMD` is not limited this way. project.env is parsed, never executed, and `loop config` refuses values that could run code.
- `ASSUMPTIONS.md` is yours: the agents change a value only to apply a decision you answered, and cite it.
- Every number in a report must carry a source, an assumption id or an [estimate] label; auditors reject unlabelled figures.
- Keep personal or confidential information about identifiable people (patients, clients, employees) out of projects: everything passes through cloud AI services and, if you use them, GitHub and ntfy.
- Runs use your agents' plan limits. Lower `MAX_ITEMS_PER_DAY` if you hit them.

## Troubleshooting

- **`loop doctor`** first: it shows which agents, Rex, settings and PATH entries are missing.
- **Antigravity returns nothing.** agy's print mode has known issues when its output isn't a terminal; the loop retries once inside a pseudo-terminal. Check `.loop/tmp/*.out.err` in the project, update agy, or set `AGY_CMD`. If agy rejects `--print-timeout`, clear it: `loop config AGY_EXTRA_ARGS=`.
- **"Paused after 3 failed runs".** Read `.loop/loop.log` and the `.loop/tmp/*.err` files, fix the cause, then `loop start <project>`.
- **Nothing happens.** `loop status` shows whether a heartbeat is running. With launchd: `launchctl print gui/$(id -u)/com.ailoop.<project>` and `.loop/launchd.log`.
- **git pull failed.** Usually a GitHub sign-in or network problem, or an edit on GitHub that conflicts with local work. Fix it in the project folder; the loop resumes on its own.

## Updating the kit

`git pull` in the kit folder; every project uses the change from its next run. Re-run `./install.sh` if `claude-commands/` changed.

## Repository structure
```
ai-loop-kit/
├── AGENTS.md                 # for AI agents: section 0 = start a loop; the rest = changing the kit
├── CLAUDE.md · GEMINI.md     # pointers to AGENTS.md for Claude Code and Antigravity
├── CHANGELOG.md              # dated log of changes to the kit
├── README.md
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
│   ├── rex.sh                # Rex status and session layout
│   ├── browser.mjs           # browser tests in headless Chrome (loop browser)
│   ├── watch.sh · watch.pl    # the live view (loop watch)
│   └── code.sh               # code projects: worktree, checks, diff
├── config/kit.env.example    # kit settings (install.sh makes config/kit.env)
├── prompts/                  # what the agents are told at each step
├── claude-commands/          # /loop-setup, /intake, /crosscheck for Claude Code
├── template/                 # files every new project starts with
└── tests/                    # smoke test with stand-in agents and Rex
```

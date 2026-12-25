# Playbook: start (or pick up) a loop

You are an AI coding agent (Claude Code, Codex or Antigravity) that the user opened in the ai-loop-kit folder to start or manage a loop. Walk them through it conversationally. Run commands from the kit folder; `bin/loop` and `bin/newloop` work even before the installer has put `loop` and `newloop` on PATH. Quote paths: the kit may sit in a folder with spaces.

Know which agent you are: `claude` (Claude Code), `codex` (Codex CLI) or `agy` (Antigravity CLI). That's the default orchestrator.

## 1. What does the user want?
If it isn't clear from their message, ask in one line: start a new project, continue an existing one (`bin/loop list`), or change the kit itself. If they want to change the kit, stop following this playbook and follow AGENTS.md sections 1–5 instead.

## 2. Check the setup
Run `bin/loop doctor` and read it.
- **Settings missing or `loop` not on PATH**: the kit isn't installed yet. Say what `./install.sh` does (checks tools, creates `config/kit.env`, links `loop` and `newloop` into `~/.local/bin`, installs Claude Code's `/intake` and `/crosscheck` commands) and run it when they agree. If doctor reports that `~/.local/bin` isn't on PATH, keep using `bin/loop` this session and give them the line for `~/.zshrc`.
- **A WARN about git data in a cloud-synced folder** (iCloud, Google Drive, Dropbox): the files can sync, but git's own data shouldn't. Offer the fix doctor shows: `GIT_DATA_DIR` for projects, `git init --separate-git-dir` for the kit itself.
- **Fewer than two agent CLIs**: the loop still works with one (both workers the same agent), but cross-checking is weaker. Mention it.

## 3. Ask the setup questions
Ask everything in **one message** (or with your structured question tool if you have one). Give each question its default so the user can answer "defaults" or just the ones they care about. Offer only agents that doctor shows as installed.

For the project, first settle the **type** if it isn't obvious: **research** (default: questions, decisions, plans; also writing such as a proposal or a guide), or **code**, building or changing an app. For code, ask for the app's folder (a git repo; for a brand-new app, offer to make the folder with `git init -b main` and a first commit, which can be empty), its test command (a new app may not have one yet: leave it out and set `CHECK_CMD` when the first item adds tests) and, if it has a web page, whether they want automated browser tests ("Browser tests" in `playbooks/crosscheck-code.md`); the workers default to `claude` + `codex`; any two of the three agents can build and audit. Code projects run supervised only for now: skip the heartbeat question, and after the intake use `playbooks/crosscheck-code.md` instead of section 6.
1. **Name** (short, e.g. `sp-finance`) and, optionally, **a folder of existing material** to copy into `sources/` (originals are left untouched).
2. **The two workers** that write and audit each other's work. Default: two *different* agents (different companies' models catch more of each other's mistakes), e.g. `claude` + `agy`, or `claude` + `codex`.
3. **The orchestrator** (plans, closes items, keeps the summary, and is the agent they'll talk to). Default: you.
4. **Building mode**, in plain words: **take turns** (`alternate`: the workers swap writer/auditor every item; default for research), **one builds, the other audits** (`fixed`: worker A always writes; ask which one), or **ask me every item** (`ask`; supervised runs only). For code, always ask this one: don't apply a default the user hasn't seen. If they answer "defaults", use `alternate` and tell them.

Only on the first setup (doctor or `bin/loop config` shows the defaults untouched and no `SETUP_DONE=1` in config/kit.env), or if they ask:
5. **Heartbeat** (what keeps it running): `rex` (default if Rex is installed: a Rex session with the orchestrator, the heartbeat, the live view and both workers, reachable from the Rex iPhone app), `launchd` (macOS background job, survives reboots, no session), or `terminal` (a terminal you keep open).
6. **Phone alerts**: `none` (default: Rex shows "waiting on you"), or `ntfy` (a push to the free ntfy app for questions that block an item).
7. **Projects folder** (`PROJECTS_DIR`, default `~/ai-projects`): where project folders go. If they want it in a synced folder, also set `GIT_DATA_DIR` to a folder outside it.
8. **Export folder** for finished results at sign-off (optional), e.g. a Google Drive folder.
9. **Models** (optional): a specific model for any agent; default is each CLI's own default. For Antigravity the flag is `--model <slug>` (`agy models` lists them). At Gemini's usage limit, steps run on `AGY_FALLBACK_MODEL` (default Claude Opus, from Antigravity's other usage pool); blank means wait instead.

## 4. Apply the answers
- Kit-wide answers: `bin/loop config HEARTBEAT=rex NOTIFY=none EXPORT_DIR="/path" SETUP_DONE=1` (plus `CLAUDE_MODEL=…`, `CODEX_MODEL=…`, `AGY_MODEL_ARGS="--model …"`, `AGY_LABEL="Gemini 4 Neon"` as needed). If they chose ntfy, show the topic (`grep NTFY_TOPIC config/kit.env`), ask them to subscribe in the ntfy app, then run `bin/loop notify-test`.
- The project: `bin/newloop <name> --orchestrator <agent> --workers <A>,<B> --roles <alternate|fixed|ask> [--from "<folder>"]`. For code add `--type code --repo "<app folder>" --check "<test command>"` (optional: `--setup "<install command>"`, `--base <branch>`, and for browser tests `--browser-page <file or http://localhost:PORT/>` with `--browser-serve "<command>"` if the app needs a server).

## 5. Intake
The project starts as a draft. Offer two ways to do the intake (drafting BRIEF, ASSUMPTIONS, AGENDA and the first questions, then an audit by a worker):
- **Here, now**: follow `playbooks/intake.md` for the new project's folder (`<PROJECTS_DIR>/<name>`, shown by newloop). Your CLI may ask permission to edit files outside the kit folder.
- **In the project's own session**: `bin/loop open <name>` (Rex) or `cd` into the project and start the orchestrator agent there; it picks up the intake itself (the project's AGENTS.md tells it how).

## 6. Start
After the user approves the brief (`loop approve <name>`, part of the intake), run `bin/loop start <name>`. With the Rex heartbeat this opens the session `loop-<name>`: the orchestrator pane (where they talk to the loop from now on, also from the Rex iPhone app), the heartbeat pane (runs every TICK_MINUTES and shows "waiting on you" when a question blocks an item), the live view (who is working on what), and one log pane per worker. Tell them in a few lines:
- talk to the orchestrator pane to check status, answer questions or give direction;
- `loop stop <name>` pauses, `loop start <name>` resumes;
- this conversation can end now.

## Existing project
Run `bin/loop status <name>`. If it's a draft, go to step 5. Otherwise ask what they'd like: open its Rex session (`bin/loop open <name>`), start or pause it, change the team or limits (`bin/loop set <name> WORKER_B=codex`, `ROLES=fixed`, `MAX_ITEMS_PER_DAY=4`, …), or talk to it here: then act as its orchestrator following `playbooks/orchestrator.md`, with the project folder's path in place of `.`.

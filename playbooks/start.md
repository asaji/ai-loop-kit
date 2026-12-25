# Playbook: start (or pick up) a loop

You are an AI coding agent (Claude Code, Codex or Antigravity) that the user opened in the ai-loop-kit folder to start or manage a loop. Walk them through it with the questions below. Run commands from the kit folder; `bin/loop` and `bin/newloop` work even before the installer has put `loop` and `newloop` on PATH. Quote paths: the kit may sit in a folder with spaces.

Know which agent you are: `claude` (Claude Code), `codex` (Codex CLI) or `agy` (Antigravity CLI). That's the default orchestrator.

## How to ask
This is an interview, not free text: whatever the user's first message is ("start a loop", "hi", a paragraph about their idea), go through the steps below in order.
- **Use your structured question tool**: `AskUserQuestion` in Claude Code, `ask_question` in Antigravity, `request_user_input` in Codex when it's available. Ask one step per call, at most 4 questions, with the recommended option first and marked "(Recommended)". These tools let the user type their own answer instead of picking one; if yours doesn't, add the option "Something else (type it)".
- **Without such a tool**, send the step as numbered questions with lettered options, always ending with "or type your own". The user can answer "1a 2c", in words, or "defaults".
- **Free text counts everywhere.** Use what they type, including extra wishes on a question. If a typed answer is unclear or can't work, ask that one question again and say why.
- **Skip what you already know** from their message or from the setup check, but show it in the summary (step 6). Fill the options with real values (their folders, their projects, installed agents), never placeholders.
- Never create or change anything before they confirm the summary.

## 1. New or existing?
First run `bin/loop doctor`, `bin/loop config` and `bin/loop list` (quietly; they feed the options).
- **Settings missing or `loop` not on PATH**: the kit isn't installed yet. Say what `./install.sh` does (checks tools, creates `config/kit.env`, links `loop` and `newloop` into `~/.local/bin`, installs Claude Code's commands) and run it when they agree. If `~/.local/bin` isn't on PATH, keep using `bin/loop` this session and give them the line for `~/.zshrc`.
- **A WARN about git data in a cloud-synced folder**: offer the fix doctor shows.
- **Fewer than two agent CLIs**: it works with one, but cross-checking is weaker. Mention it.

Then ask:

| Question | Options |
|---|---|
| **What would you like to do?** | Start a new project · Continue an existing project (only if there are any) · Change the kit's settings |
| **What kind of project?** (applies to a new one) | Research, a decision or a plan · Writing (proposal, guide) · Change an app I already have · Build a new app |

Existing project: go to "Existing project" below. Kit settings: ask step 5b, then stop. Changing the kit's own code: follow AGENTS.md sections 1–5 instead.

## 2. The goal (free text)
Ask in a normal message, because the answer is open: **"In your own words: what do you want to end up with, and is there anything I should know? Paste notes or a voice-memo transcript if you have one."** Skip it if their first message already says so. Keep their words for step 7.

## 3. Where things go
Suggest names and paths from the goal and the settings, and show full paths.

| Question | Options | Becomes |
|---|---|---|
| **Name?** | two or three short names that fit the goal, e.g. `sp-finance` | `newloop <name>` |
| **Where should the project folder go?** (the loop's reports, reviews and decisions) | `<PROJECTS_DIR>/<name>` (Recommended) · one or two other likely places, e.g. beside the user's material or app | `--in <parent folder>` when it isn't PROJECTS_DIR |
| **Where should its git repo go?** (the history on this computer) | `<GIT_DATA_DIR>` if set (Recommended) · inside the project folder · if the project folder is cloud-synced, offer a folder outside the cloud instead of "inside" | `--git-data <folder>` or `--git-data inside` when it isn't the default |
| **A copy on GitHub?** | Private repo called `<name>` (Recommended when `gh` is signed in) · No, only on this computer. A typed `owner/name` works too | `--github <[owner/]name>` or `--no-github` |

The project folder can't be inside the kit or the app. The repos `newloop` creates are always private.

## 4. What it works on
**Research or writing:**

| Question | Options | Becomes |
|---|---|---|
| **Do you have existing material to copy in?** (the originals aren't changed) | No, start fresh · Yes: type the folder's path | `--from <folder>` |
| **How freely may it follow up on new questions?** | Within the brief, asking about the edges (Recommended) · Only suggest them to me · Follow anything important | `AUTONOMY=scoped` / `propose` / `open` |

**An app** (two calls if needed):

| Question | Options | Becomes |
|---|---|---|
| **Where is the app's folder?** For a new app: where should it go? | git repos you can see near the usual places · type a path | `--repo <folder>` |
| **Which branch do changes start from?** (skip for a new app) | the branch it's on (Recommended) · other likely branches | `--base <branch>` |
| **How is it tested?** | the command you found in the app (package.json, Makefile, ...) · no tests yet | `--check "<command>"`; without tests leave it out and set `CHECK_CMD` when the first item adds some |
| **Test it in a real browser after every build?** (only if it has a web page) | Yes (Recommended) · No | `--browser-page`, `--browser-serve` ("Browser tests" in `playbooks/crosscheck-code.md`) |

Look at the app first (without changing it) to find the branch, the test command and whether a fresh copy needs an install step (`--setup "<command>"`). Not a git repo yet, or without a commit: `git init -b main` and a first commit are needed; for a new app the first commit can be empty (`git commit --allow-empty`). Put that in the summary. For an existing app folder, check for secrets and large files before that first commit.

## 5. Who does what
Offer only agents doctor shows as installed.

| Question | Options | Becomes |
|---|---|---|
| **Which two agents write and check each other's work?** | two *different* ones: for research `DEFAULT_WORKERS`, for an app `claude` + `codex` (Recommended) · the other pairs | `--workers <A>,<B>` |
| **Who builds and who audits?** | Take turns (Recommended for research) · `<A>` always builds, `<B>` audits · `<B>` always builds, `<A>` audits · Ask me for every item (apps only) | `--roles alternate` / `fixed` (put the builder first in `--workers`) / `ask` |
| **Who runs it and talks with you?** (plans, keeps the summary) | you (Recommended) · the other agents | `--orchestrator <agent>` |

For an app, always ask who builds: don't apply a default the user hasn't seen. If they answer "defaults", use `alternate` and tell them.

### 5b. Kit settings (first time only)
Ask these only if config/kit.env has no `SETUP_DONE=1`, or if the user wants to change settings. They apply to every project. Skip the heartbeat if this is their first project and it's an app: apps run supervised only for now.

| Question | Options | Becomes |
|---|---|---|
| **What keeps it running?** | Rex: a session you can also check from the Rex iPhone app (Recommended if installed) · A background job that survives restarts (macOS) · A terminal I keep open | `HEARTBEAT=rex` / `launchd` / `terminal` |
| **Phone alerts when a question blocks it?** | No (Recommended) · Yes, with the free ntfy app | `NOTIFY=none` / `ntfy` |
| **Default folder for projects?** Ask this one before step 3 | `~/ai-projects` · type a path. For a synced folder, also ask where git data goes, outside it | `PROJECTS_DIR`, `GIT_DATA_DIR` |
| **Copy finished results somewhere?** | No · type a folder, e.g. in Google Drive | `EXPORT_DIR` |

Models: mention that each agent uses its own default model and that they can name another (`CLAUDE_MODEL=…`, `CODEX_MODEL=…`, `AGY_MODEL_ARGS="--model <slug>"` with `AGY_LABEL="…"`; `agy models` lists them). At Gemini's usage limit, steps run on `AGY_FALLBACK_MODEL` (default Claude Opus, from Antigravity's other usage pool); blank means wait instead.

## 6. Confirm
Show a short summary with every value, including those you filled in yourself: goal, type, name, project folder, git repo, GitHub, material or app folder (with branch, test command, browser tests), workers, who builds, orchestrator, and any kit settings. Then ask: **Create it (Recommended) · Change something**. For a change, ask only about that part, then show the summary again.

## 7. Create it
- Kit settings, if asked: `bin/loop config HEARTBEAT=rex NOTIFY=none SETUP_DONE=1 ...`. If they chose ntfy, show the topic (`grep NTFY_TOPIC config/kit.env`), ask them to subscribe in the ntfy app, then run `bin/loop notify-test`.
- The project: `bin/newloop <name> --orchestrator <agent> --workers <A>,<B> --roles <mode>` plus the options from steps 3 and 4; for an app, `--type code --repo "<folder>"`. Quote paths and write `~` out in full. Then `bin/loop set <name> AUTONOMY=<choice>` if it isn't `scoped`.
- Save the goal in the user's own words, and any wishes they typed along the way, in the project's `sources/setup-notes.md`, then `bin/loop commit <name> "Setup notes"`. The intake starts from that file, also in another session. Leave out personal or confidential information about identifiable people and tell the user you did.

## 8. Intake
The project starts as a draft. Offer two ways to do the intake (drafting BRIEF, ASSUMPTIONS, AGENDA and the first questions, then an audit by a worker):
- **Here, now**: follow `playbooks/intake.md` for the new project's folder (shown by newloop). Your CLI may ask permission to edit files outside the kit folder.
- **In the project's own session**: `bin/loop open <name>` (Rex) or `cd` into the project and start the orchestrator agent there; it picks up the intake itself (the project's AGENTS.md tells it how).

## 9. Start
After the user approves the brief (`loop approve <name>`, part of the intake), run `bin/loop start <name>`. With the Rex heartbeat this opens the session `loop-<name>`: the orchestrator pane (where they talk to the loop from now on, also from the Rex iPhone app), the heartbeat pane (runs every TICK_MINUTES and shows "waiting on you" when a question blocks an item), the live view (who is working on what), and one log pane per worker. Tell them in a few lines:
- talk to the orchestrator pane to check status, answer questions or give direction;
- `loop stop <name>` pauses, `loop start <name>` resumes;
- this conversation can end now.

For an app, skip this: it runs supervised only, with `playbooks/crosscheck-code.md`.

## Existing project
1. Ask **which one** (from `bin/loop list`: name and status; most likely ones first, others by typing the name). Skip it if they named one, or if there is only one.
2. Run `bin/loop status <name>` and say in two or three lines where it stands, with any open questions.
3. Ask **what next**, offering what fits its status:

| Status | Options |
|---|---|
| draft | Finish the intake (step 8) · Change the setup |
| approved, paused | Run one item now while I watch · Start or resume it (research only) · Answer its open questions · Change the team or limits |
| active | Open its session (`bin/loop open <name>`) · Answer its open questions · Pause it · Change the team or limits |
| signoff | Read the summary and sign off · Ask for more work first |
| dormant | Reopen it with new questions (`bin/loop reopen <name>`) |

4. For "Change the team or limits", ask step 5's questions with the current values marked, plus items per day and audit rounds, and apply them with `bin/loop set <name> WORKER_B=codex ROLES=fixed MAX_ITEMS_PER_DAY=4 ...`.
5. For anything else, act as its orchestrator following `playbooks/orchestrator.md`, with the project folder's path in place of `.`.

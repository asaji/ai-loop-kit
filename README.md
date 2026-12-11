# ai-loop-kit

A Claude + Gemini research loop that runs while you do other things. Claude Code writes, Gemini 4 Neon (through Antigravity CLI) audits independently, and you make the decisions from your phone.

```
            BRIEF.md  (your question, scope, definition of done)
                │
   ┌────────────▼────────────┐
   │ plan: pick next question │◄──────────────────────────────┐
   └────────────┬────────────┘                                │
                ▼                                             │
   Claude drafts report ──► Gemini audits ──► Claude responds │
                ▲              │   point by point, revises    │
                └── REVISE ────┘   (max 3 rounds)             │
                               │ PASS                         │
                               ▼                              │
            close: follow-up questions → AGENDA.md ───────────┘
            every 3 items: SUMMARY.md rewritten
            questions for you → DECISIONS.md → phone notification
            definition of done met → "ready for sign-off"
```

Each project is its own git repo (and private GitHub repo). Every step is a commit, so you can see exactly what Gemini flagged and what changed, and roll back anything.

## One-time setup (on the Mac that will run the loop)

The spare M1 is the natural host: it's always on. Do this there.

1. **Clone the kit onto that Mac, outside iCloud.** Git and iCloud/Drive sync don't mix (sync makes duplicate `file 2.md` copies and evicts files from the disk):
   ```bash
   mkdir -p ~/ai-projects
   git clone https://github.com/asaji/ai-loop-kit ~/ai-projects/ai-loop-kit
   cd ~/ai-projects/ai-loop-kit
   ```
2. **Sign in to the tools once, interactively:** `claude` (Claude Code), `agy` (Antigravity CLI: headless runs reuse this sign-in), and optionally `gh auth login` (GitHub CLI, `brew install gh`) so new projects get a private repo.
3. **Run the installer:**
   ```bash
   ./install.sh
   ```
   (`--github` is only for a copy of the kit that isn't on GitHub yet: it creates the private repo and pushes.) It checks the tools, creates `config/kit.env` with a random notification topic, finds your Google Drive "AI Projects" folder for sign-off copies, links `loop` and `newloop` into `~/.local/bin`, and installs the `/intake` and `/crosscheck` commands into Claude Code.
4. **Pin the reviewer to Neon.** The installer prints the model options from `agy --help`. Put the flag that selects Gemini 4 Neon into `config/kit.env`, e.g. `REVIEW_MODEL_ARGS="--model <name agy uses for Neon>"`. (If agy has no model flag, set Neon as agy's default model inside agy, and leave this blank.)
5. **Phone notifications:** install the free **ntfy** app on your iPhone, subscribe to the topic the installer printed, then run `loop notify-test`. Topics on ntfy.sh are public but unguessable; with `NTFY_DETAIL="counts"` only numbers are sent, no question titles.
6. **Keep the Mac awake and logged in.** Unattended runs use launchd, which needs your user session. On the M1: System Settings → Energy (or `sudo pmset -c sleep 0`), and stay logged in.
7. **Check the plumbing** (no AI calls): `bash tests/smoke.sh`.

## Start a project

**Existing work** (e.g. a folder of SP finance notes):
```bash
newloop sp-finance --from "/path/to/existing folder"   # copies it into sources/; originals untouched
cd ~/ai-projects/sp-finance && claude
/intake
```
Claude reads everything in `sources/`, drafts BRIEF, ASSUMPTIONS (every number it found, with where it came from), AGENDA (what's answered, what's missing) and a first SUMMARY, and lists any conflicting numbers as questions. Gemini then audits that setup. You review it once (15–20 minutes) and approve.

**New idea:**
```bash
newloop or-block-utilization
cd ~/ai-projects/or-block-utilization && claude
/intake
```
With no files to read, Claude interviews you (6–8 questions), or drafts from a paragraph or voice-memo transcript you paste. Gemini checks that the definition of done is testable and the scope is tight. You approve.

Nothing runs unattended until you've approved the brief.

## Run it

| | |
|---|---|
| `/crosscheck` in Claude Code | One item, supervised: you watch, overrule, and settle disagreements on the spot. Good for the first few items. |
| `loop start <project>` | Unattended: a run every 30 minutes; each run finishes at most one item. |
| `loop stop <project>` | Stop unattended runs. |
| `loop once <project>` | One item now, in the terminal (headless, but you see the log). |
| `loop status <project>` / `loop list` | Where things stand. |
| `loop digest <project>` | Send the phone digest now. |
| `loop signoff <project>` | Accept the result: copies the final summary and `outputs/` to Drive, project goes dormant. |
| `loop reopen <project>` | Wake a finished project to add questions. |

## Answering questions

Questions land in `DECISIONS.md`:
- **[BLOCKING]** pauses that one item (others keep going) and pings you right away, except during quiet hours (21:00–07:00 by default; held until morning).
- **[CAN-WAIT]** comes in the digest (07:00 and 17:00 by default). Until you answer, the loop uses the stated default and marks that work [provisional].

To answer, type after `- Answer:` and save, on your Mac or in the GitHub app on your phone (the loop pulls before every run). Tapping a notification opens `DECISIONS.md` on GitHub.

## Settings

- **Per project** (`project.env`): `AUTONOMY` (propose / scoped / open), `MAX_ROUNDS` (3), `MAX_ITEMS_PER_DAY` (6), `MAX_DEPTH` (2), `SUMMARY_EVERY` (3), `TICK_MINUTES` (30).
- **Kit-wide** (`config/kit.env`): projects folder, reviewer model flags, time limits, notification topic and quiet hours, Drive export folder, GitHub behaviour. `REVIEW_CMD` swaps agy for any command that reads the prompt on stdin, e.g. a direct Gemini API script, if agy's headless mode misbehaves.

## When does it stop?

- An **item** closes when Gemini's review has no must-fix findings, or after `MAX_ROUNDS` reviews (leftover disagreements become a BLOCKING question for you).
- The **project** reaches "ready for sign-off" when the planner finds nothing eligible left, or the summary step judges every point of BRIEF.md's definition of done met (or waiting only on you). It stops itself and notifies you.
- **Guard rails:** daily item cap, follow-up depth cap, a 40-minute limit per Claude step and 20 per review, a lock so runs never overlap, and an automatic pause after 3 failed runs in a row.

## Safety

- Unattended Claude steps may only read, write and edit files in the project folder and search the web: no shell commands. Gemini gets everything in its prompt and is told not to touch files; if it changes anything anyway, the change is set aside with `git stash`.
- `ASSUMPTIONS.md` is yours: the AIs change a value only to apply a decision you answered, and cite it.
- Every number in a report must carry a source, an assumption id or an [estimate] label; the reviewer rejects unlabelled figures.
- Keep patient-identifying information out of projects: everything passes through two cloud models, GitHub and (briefly) ntfy.
- Runs use your Claude and Google AI plan limits. Lower `MAX_ITEMS_PER_DAY` if you hit them.

## Troubleshooting

- **Reviews come back empty.** agy's print mode has known issues when its output isn't a terminal; the loop retries once inside a pseudo-terminal. If it still fails, check `.loop/tmp/review.err` in the project, update agy, or set `REVIEW_CMD`.
- **"Paused after 3 failed runs".** Read `.loop/loop.log` and the `.loop/tmp/*.err` files, fix the cause, then `loop start <project>`.
- **Nothing happens on schedule.** `launchctl print gui/$(id -u)/com.ailoop.<project>` shows the job; `.loop/launchd.log` has its output. The Mac must be awake and you logged in.
- **git pull failed.** Usually a GitHub sign-in or network problem, or an edit on GitHub that conflicts with local work. Fix it in the project folder; the loop resumes on its own.

## Updating the kit

Edit the kit in its clone, commit and push. On the Mac that runs the loop, `git pull` in `~/ai-projects/ai-loop-kit` picks up the change for every project from its next run; re-run `./install.sh` only if `claude-commands/` changed.

## Repository Structure
```
ai-loop-kit/
├── AGENTS.md                 # context and rules for AI agents editing the kit
├── CLAUDE.md                 # Claude Code pointer to AGENTS.md and CHANGELOG.md
├── CHANGELOG.md              # dated log of changes to the kit
├── README.md
├── install.sh                # one-time setup
├── bin/
│   ├── loop                  # run and manage projects
│   └── newloop               # create a project from the template
├── lib/common.sh             # shared shell helpers (bash 3.2 compatible)
├── config/kit.env.example    # kit settings (install.sh makes config/kit.env)
├── prompts/                  # what Claude and Gemini are told at each step
│   ├── _rules.md             #   house rules for every Claude step
│   ├── plan.md · author-draft.md · author-revise.md · close.md · summary.md
│   └── review.md · intake-review.md   (Gemini)
├── claude-commands/          # /intake and /crosscheck for Claude Code
├── template/                 # files every new project starts with
└── tests/                    # smoke test with stand-in claude/agy
```

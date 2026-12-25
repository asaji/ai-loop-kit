# ai-loop-kit

**Two AI agents check each other's work, and you make the decisions.** One writes a report or builds a change to an app. A different one audits it. The first fixes what the audit found, and nothing passes until the auditor agrees or the question comes to you.

It works with **Claude Code**, **Codex** and **Antigravity** (Gemini), in any combination. You talk to one agent, the **orchestrator**, in plain language. It runs the rest.

```
 you ◄──► orchestrator ──► worker A writes ──► worker B audits ──► passed
             plans              ▲                    │
                                └── fix and retry ◄──┘
```

## What can I use it for?

| | Works for | How it runs |
|---|---|---|
| **Research** | Questions to answer and decisions to make: comparing options, market or literature reviews, cost analyses, plans | By itself, item after item, or one item at a time while you watch |
| **Apps** | Features and fixes in an app that's in a git repo (a new, empty one is fine) | One item at a time, with you there |
| **Writing** | Letters, proposals, guides, policies. Uses the research setup, so each text arrives inside a report with sources and notes | Same as research |

**Not a good fit:** work that needs your email, calendar or other accounts; running data analysis code in a research project; quick one-off questions, where asking a single agent is faster. Slides and spreadsheets aren't cross-checked: ask the orchestrator to make them from the finished reports.

## Get started

**1. Check you have:**
- a Mac or Linux computer with git (Windows isn't supported or tested)
- at least one of these agents, better two different ones: [Claude Code](https://code.claude.com/docs/en/setup) (`claude`), [Codex CLI](https://learn.chatgpt.com/docs/codex/cli) (`codex`), [Antigravity CLI](https://antigravity.google/docs/getting-started/?tab=cli) (`agy`)

Open each agent once and sign in. The loop uses your own accounts and their usage limits.

**2. Download the kit and open an agent in it:**

```bash
git clone https://github.com/asaji/ai-loop-kit ~/ai-loop-kit
cd ~/ai-loop-kit
claude        # or: codex, or: agy
```

**3. Say "start a loop".** The agent installs the kit, then asks a few questions, one step at a time: new or existing project, your goal, where the project folder and its git repo go, and which agents build and audit. Pick an option or type your own answer; "defaults" works too. It shows a summary before it creates anything.

**4. Agree on the plan.** It drafts a short brief with you: the question, what "done" means, and the first items. Another agent checks the brief, and you approve it.

**5. Let it work.** For research, it carries on by itself while your computer is awake, or does one item while you watch. For an app, you go through the items together.

Each project gets its own folder, in `~/ai-projects` unless you choose another place, not in the kit folder. For your next project, open an agent in the kit folder again and say "start a loop".

## Talking to it

Open your orchestrator agent in the project's folder, or run `loop open <project>` if you use [Rex](https://www.superlogical.com/rex), an optional terminal app you can also check from your phone. Then just ask:

- "Where are we?" · "What did we find about X?"
- "Answer D-004: use 4 days."
- "Make this question the top priority." · "Drop that one."
- "Run the next item with me watching."
- "Make Codex the builder." · "Take turns building."
- "Pause." · "Resume."

When the agents need you, the question goes in the project's `DECISIONS.md`. **[BLOCKING]** questions pause that one item. **[CAN-WAIT]** questions don't: the loop uses a stated default until you answer.

## Where to find the results

| In the project folder | What it is |
|---|---|
| `SUMMARY.md` | The current answer, on one page |
| `reports/` | One report, or one change note, per item |
| `reviews/` | What the auditor said, and how it was dealt with |
| `DECISIONS.md` | Questions for you |
| `BRIEF.md`, `ASSUMPTIONS.md`, `AGENDA.md` | The plan: goal, your numbers, what's next. Edit them any time |

For an app, each item is a separate git branch (`loop/<project>-<item>`). Your own copy of the app isn't touched, and nothing is merged for you.

## Handy commands

| | |
|---|---|
| `loop status <project>` | Where it stands |
| `loop watch <project>` | Live view of who is doing what (`loop watch --demo` shows an example) |
| `loop start <project>` / `loop stop <project>` | Run it / pause it (research) |
| `loop usage <project>` | Tokens used |
| `loop doctor` | What's installed and what's missing. Try this first when something is wrong |

If `loop` isn't found, open a new terminal, or run `~/ai-loop-kit/bin/loop` instead.

## Before you use it

- **Everything goes through the AI services you choose.** Keep personal or confidential information about identifiable people (patients, clients, employees) out of projects.
- **App projects run code the agents just wrote on your computer**, through your test command, without a sandbox. Use it only on apps where that's acceptable.
- **It uses your plans' limits.** Every item takes several agent runs. A research project stops at 6 items a day unless you change that.
- An audit catches a lot, not everything. Check what matters before you rely on it.

## More

- [docs/REFERENCE.md](docs/REFERENCE.md): app projects and browser tests, all commands and settings, safety details, troubleshooting
- [CHANGELOG.md](CHANGELOG.md): what changed
- **Update the kit:** run `git pull`, then `./install.sh`, in the kit folder. Your settings and projects are kept.

## License

[MIT](LICENSE): free to use, change and share.

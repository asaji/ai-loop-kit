# {{PROJECT_NAME}}

A cross-checking AI loop, created {{CREATED}} with ai-loop-kit. An orchestrator agent plans; of two worker agents, one writes and the other audits; you decide. The team and who builds are set in `project.env`. With `TYPE=code` there, the loop changes an app instead of writing reports, always with you there.

- **Start here:** SUMMARY.md (the current answer) and DECISIONS.md (questions waiting on you).
- **What it's trying to answer:** BRIEF.md.
- **Your numbers:** ASSUMPTIONS.md.

## Talking to the loop
Open the orchestrator in this folder (`claude`, `codex` or `agy`), or `loop open {{PROJECT_NAME}}` for its Rex session. Ask it where things stand, answer questions, add or reprioritize agenda items, or have it run one item with you watching.

## Commands
| | |
|---|---|
| `loop start {{PROJECT_NAME}}` | Run it (opens the Rex session with the heartbeat). Research only |
| `loop stop {{PROJECT_NAME}}` | Pause |
| `loop status {{PROJECT_NAME}}` | Where it stands |
| `loop watch {{PROJECT_NAME}}` | Live view of the agents at work |
| `loop usage {{PROJECT_NAME}}` | Tokens used, per agent and per item |
| `loop open {{PROJECT_NAME}}` | Open its Rex session |
| `loop browser {{PROJECT_NAME}}` | Apps: run the browser tests now |
| `loop nudge {{PROJECT_NAME}}` | Run now (after you answer a question) |
| `loop set {{PROJECT_NAME}} KEY=value` | Change the team or limits (project.env) |
| `loop signoff {{PROJECT_NAME}}` | Accept the result; copy finished products to the export folder |

## Repository Structure
```
{{PROJECT_NAME}}/
├── AGENTS.md          # context and rules for all AI agents (section 0: the orchestrator)
├── CLAUDE.md          # Claude Code pointer to AGENTS.md
├── GEMINI.md          # Antigravity pointer to AGENTS.md
├── CHANGELOG.md       # dated log of what each agent did
├── README.md
├── BRIEF.md           # question, audience, definition of done, scope
├── ASSUMPTIONS.md     # your numbers
├── AGENDA.md          # research questions, or changes to build
├── DECISIONS.md       # questions for you
├── SUMMARY.md         # current one-page answer
├── project.env        # team and loop settings
├── reports/           # one report (or change note) per agenda item
├── reviews/           # audits and the authors' responses
├── sources/           # your original material (read-only)
├── outputs/           # decks, memos, spreadsheets made on request
├── worktree/          # apps only: the loop's private copy of the app (not committed)
└── .loop/             # loop state and logs
```

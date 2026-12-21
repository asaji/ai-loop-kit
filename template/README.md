# {{PROJECT_NAME}}

A cross-checking AI research loop, created {{CREATED}} with ai-loop-kit. An orchestrator agent plans; two worker agents take turns writing and auditing each other's reports; you decide. The team is set in `project.env`.

- **Start here:** SUMMARY.md (the current answer) and DECISIONS.md (questions waiting on you).
- **What it's trying to answer:** BRIEF.md.
- **Your numbers:** ASSUMPTIONS.md.

## Talking to the loop
Open the orchestrator in this folder (`claude`, `codex` or `agy`), or `loop open {{PROJECT_NAME}}` for its Rex session. Ask it where things stand, answer questions, add or reprioritize agenda items, or have it run one item with you watching.

## Commands
| | |
|---|---|
| `loop start {{PROJECT_NAME}}` | Run it (opens the Rex session with the heartbeat) |
| `loop stop {{PROJECT_NAME}}` | Pause |
| `loop status {{PROJECT_NAME}}` | Where it stands |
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
├── AGENDA.md          # research questions
├── DECISIONS.md       # questions for you
├── SUMMARY.md         # current one-page answer
├── project.env        # team and loop settings
├── reports/           # one report per agenda item
├── reviews/           # audits and the authors' responses
├── sources/           # your original material (read-only)
├── outputs/           # decks, memos, spreadsheets made on request
└── .loop/             # loop state and logs
```

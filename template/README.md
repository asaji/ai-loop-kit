# {{PROJECT_NAME}}

A Claude + Gemini research loop, created {{CREATED}} with ai-loop-kit.

- **Start here:** SUMMARY.md (the current answer) and DECISIONS.md (questions waiting on you).
- **What it's trying to answer:** BRIEF.md.
- **Your numbers:** ASSUMPTIONS.md.

## Commands
| | |
|---|---|
| `/intake` (in Claude Code) | Draft or revisit the brief, assumptions and agenda |
| `/crosscheck` (in Claude Code) | One supervised item, step by step |
| `loop start {{PROJECT_NAME}}` | Run unattended on this Mac |
| `loop stop {{PROJECT_NAME}}` | Stop unattended runs |
| `loop status {{PROJECT_NAME}}` | Where it stands |
| `loop signoff {{PROJECT_NAME}}` | Accept the result; copy finished products to Drive |

## Repository Structure
```
{{PROJECT_NAME}}/
├── AGENTS.md          # context and rules for all AI agents
├── CLAUDE.md          # Claude Code pointer to AGENTS.md and CHANGELOG.md
├── CHANGELOG.md       # dated log of what each agent did
├── README.md
├── BRIEF.md           # question, audience, definition of done, scope
├── ASSUMPTIONS.md     # your numbers
├── AGENDA.md          # research questions
├── DECISIONS.md       # questions for you
├── SUMMARY.md         # current one-page answer
├── project.env        # loop settings
├── reports/           # one report per agenda item
├── reviews/           # Gemini reviews and Claude responses
├── sources/           # your original material (read-only)
├── outputs/           # decks, memos, spreadsheets made on request
└── .loop/             # loop state
```

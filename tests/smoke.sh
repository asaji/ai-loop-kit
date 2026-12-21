#!/usr/bin/env bash
# tests/smoke.sh — end-to-end check of the loop plumbing with stand-in
# agent CLIs (tests/mock-claude, mock-codex, mock-agy -> mock_agent.py)
# and a stand-in Rex (tests/mock-rex), so no AI calls are made.
# Usage: bash tests/smoke.sh      (needs git, perl, python3)
set -euo pipefail
KIT=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/ailoop-smoke.XXXXXX")
fails=0
check() { if eval "$2"; then echo "  pass  $1"; else echo "  FAIL  $1"; fails=$((fails + 1)); fi; }

mkdir -p "$T/kit"
(cd "$KIT" && tar -cf - --exclude .git --exclude config/kit.env .) | (cd "$T/kit" && tar -xf -)
cat >"$T/kit/config/kit.env" <<EOF
PROJECTS_DIR="$T/projects"
CLAUDE_BIN="$KIT/tests/mock-claude"
CODEX_BIN="$KIT/tests/mock-codex"
AGY_BIN="$KIT/tests/mock-agy"
AGY_EXTRA_ARGS=""
REX_BIN="$KIT/tests/mock-rex"
HEARTBEAT="rex"
GITHUB_AUTO_CREATE=0
DIGEST_HOURS="99"
EOF
export MOCK_LOG_DIR="$T"
export GIT_AUTHOR_NAME=smoke GIT_AUTHOR_EMAIL=smoke@example.com
export GIT_COMMITTER_NAME=smoke GIT_COMMITTER_EMAIL=smoke@example.com
unset REX_BLOCK REX_STATUS_OUT
L="$T/kit/bin/loop"
N="$T/kit/bin/newloop"
add_items() { # "A-001 First" "A-002 Second" ...
  local spec items="" id q
  for spec in "$@"; do
    id=${spec%% *}; q=${spec#* }
    items="$items- [ ] $id | p:9 | depth:0 | parent:- | $q\\n"
  done
  perl -0pi -e "s/## Queue\\n/## Queue\\n$items/" AGENDA.md
  git commit -qam "test agenda"
}

echo "Smoke test in $T"

echo "1. Default team (orchestrator claude; workers claude + agy; alternating)"
"$N" demo >/dev/null
cd "$T/projects/demo"
add_items "A-001 First question" "A-002 Second question"
check "team written to project.env" "grep -q '^WORKER_B=agy' project.env && grep -q '^ROLES=alternate' project.env"
check "refuses to run before approval" "! '$L' once . >/dev/null 2>&1"
"$L" review-intake . >/dev/null 2>&1
check "intake audited by the worker that isn't the orchestrator" "grep -q 'worker B' reviews/intake-review.md"
"$L" approve . >/dev/null 2>&1

MOCK_BLOCK_ITEM=A-001 "$L" once . >/dev/null 2>&1
check "first item built by worker A, blocked, parked" "grep -q 'BUILDER=A' .loop/parked/A-001 && grep -q 'built by claude' reports/a-001-mock.md"
"$L" once . >/dev/null 2>&1
check "second item built by worker B (agy, file blocks)" "grep -q 'built by agy' reports/a-002-mock.md && grep -q 'revised by agy' reports/a-002-mock.md"
check "agy's response file written" "[ -s reviews/a-002-r1-response.md ]"
check "second item audited by claude in read mode" "grep -q 'Reviewer: Claude Code (worker A)' reviews/a-002-r1-review.md && grep -q 'Bash,Write,Edit' '$T/mock-claude-args.log'"
check "second item closed after two audits" "grep -q 'closed	A-002	pass r2' .loop/history.tsv"
check "follow-up question added" "grep -q 'parent:A-002' AGENDA.md"

perl -0pi -e 's/(### D-001.*?- Answer:)\n/$1 yes\n/s' DECISIONS.md
git commit -qam "answer"
"$L" once . >/dev/null 2>&1
check "answered item resumed and closed by its builder" "grep -q 'closed	A-001' .loop/history.tsv && grep -q 'revised by claude' reports/a-001-mock.md"

for _ in 1 2 3 4 5 6; do
  [ "$(cat .loop/status)" = signoff ] && break
  "$L" once . >/dev/null 2>&1 || true
done
check "reaches sign-off when the queue is empty" "[ \"\$(cat .loop/status)\" = signoff ]"
check "every commit left a clean tree" "[ -z \"\$(git status --porcelain)\" ]"

echo "2. Orchestrator agy (file blocks); workers codex + claude; fixed roles"
"$N" demo2 --orchestrator agy --workers codex,claude --roles fixed >/dev/null
cd "$T/projects/demo2"
add_items "A-001 Only question"
"$L" approve . >/dev/null 2>&1
MOCK_AGY_EVIL=1 "$L" once . >/dev/null 2>&1
check "agy planned and closed the item" "grep -q 'closed	A-001	pass r2' .loop/history.tsv"
check "codex built it in its write sandbox" "grep -q 'built by codex' reports/a-001-mock.md && grep -q 'workspace-write' '$T/mock-codex-args.log'"
check "close entry inserted in CHANGELOG" "grep -q 'mock agy — A-001 closed' CHANGELOG.md"
check "file blocks can't touch disallowed files" "! grep -q EVIL project.env"
"$L" once . >/dev/null 2>&1
check "fixed roles: worker A builds again" "grep -q 'planned	A-002.*builder=A:codex' .loop/history.tsv"
check "clean tree" "[ -z \"\$(git status --porcelain)\" ]"

echo "3. Settings"
check "loop set accepts a valid change" "'$L' set demo2 WORKER_B=agy >/dev/null && grep -q '^WORKER_B=agy' project.env"
check "loop set rejects an unknown agent" "! '$L' set demo2 WORKER_B=gpt >/dev/null 2>&1"
check "loop set rejects an unknown key" "! '$L' set demo2 FOO=1 >/dev/null 2>&1"
check "loop config rejects a bad heartbeat" "! '$L' config HEARTBEAT=cron >/dev/null 2>&1"
check "loop config rejects shell syntax" "! '$L' config 'EXPORT_DIR=\$(touch $T/pwned)' >/dev/null 2>&1 && [ ! -e '$T/pwned' ]"
check "loop config sets a value" "'$L' config NOTIFY=none >/dev/null && grep -q '^NOTIFY=\"none\"' '$T/kit/config/kit.env'"
check "loop doctor runs" "'$L' doctor >/dev/null"

echo "4. Rex heartbeat"
"$N" demo3 >/dev/null
cd "$T/projects/demo3"
add_items "A-001 Question that blocks"
"$L" approve . >/dev/null 2>&1
"$L" start demo3 >/dev/null 2>&1
check "loop start opens the Rex session" "grep -q '^new loop-demo3' '$T/rex.log'"
check "session has heartbeat and worker panes" "grep -q 'label heartbeat.*bash -lc' '$T/rex.log' && grep -q 'label worker-a' '$T/rex.log' && grep -q 'label worker-b' '$T/rex.log'"
check "status is active" "[ \"\$(cat .loop/status)\" = active ]"
MOCK_BLOCK_ITEM=A-001 LOOP_RUN_MAX_TICKS=1 LOOP_RUN_POLL_SEC=0 REX_STATUS_OUT="$T/osc.txt" \
  "$L" run demo3 >"$T/run.out" 2>&1
check "heartbeat reported work to Rex" "grep -q '7501;state=working' '$T/osc.txt'"
check "heartbeat reported a question for you" "grep -q '7501;state=blocked:kind=question' '$T/osc.txt' && grep -q 'question(s) for you (D-001)' '$T/run.out'"
check "heartbeat cleaned up its pid file" "[ ! -f .loop/run.pid ]"
"$L" stop demo3 >/dev/null 2>&1
check "loop stop pauses" "[ \"\$(cat .loop/status)\" = paused ]"

echo
if [ "$fails" -eq 0 ]; then echo "All checks passed."; [ -n "${KEEP:-}" ] || rm -rf "$T"; else echo "$fails check(s) failed; files kept in $T"; exit 1; fi

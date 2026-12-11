#!/usr/bin/env bash
# tests/smoke.sh — end-to-end check of the loop plumbing with stand-in
# "claude" and "agy" programs (tests/mock-*), so no AI calls are made.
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
AGY_BIN="$KIT/tests/mock-agy"
GITHUB_AUTO_CREATE=0
DIGEST_HOURS="99"
EOF
export MOCK_LOG_DIR="$T"
export GIT_AUTHOR_NAME=smoke GIT_AUTHOR_EMAIL=smoke@example.com
export GIT_COMMITTER_NAME=smoke GIT_COMMITTER_EMAIL=smoke@example.com
L="$T/kit/bin/loop"

echo "Smoke test in $T"
"$T/kit/bin/newloop" demo >/dev/null
cd "$T/projects/demo"
perl -0pi -e 's/## Queue\n/## Queue\n- [ ] A-001 | p:9 | depth:0 | parent:- | First question\n- [ ] A-002 | p:8 | depth:0 | parent:- | Second question\n/' AGENDA.md
git commit -qam "test agenda"

check "refuses to run before approval" "! '$L' once . >/dev/null 2>&1"
"$L" review-intake . >/dev/null 2>&1
check "intake review written" "[ -s reviews/intake-gemini.md ]"
"$L" approve . >/dev/null 2>&1

MOCK_BLOCK_ITEM=A-001 "$L" once . >/dev/null 2>&1
check "blocked item is parked" "[ -f .loop/parked/A-001 ]"
"$L" once . >/dev/null 2>&1
check "second item closed after review" "grep -q 'closed	A-002	pass r2' .loop/history.tsv"
check "follow-up question added" "grep -q 'parent:A-002' AGENDA.md"

perl -0pi -e 's/(### D-001.*?- Answer:)\n/$1 yes\n/s' DECISIONS.md
git commit -qam "answer"
"$L" once . >/dev/null 2>&1
check "answered item resumed and closed" "grep -q 'closed	A-001' .loop/history.tsv"

for _ in 1 2 3 4 5 6; do
  [ "$(cat .loop/status)" = signoff ] && break
  "$L" once . >/dev/null 2>&1 || true
done
check "reaches sign-off when the queue is empty" "[ \"\$(cat .loop/status)\" = signoff ]"
check "every commit left a clean tree" "[ -z \"\$(git status --porcelain)\" ]"

echo
if [ "$fails" -eq 0 ]; then echo "All checks passed."; rm -rf "$T"; else echo "$fails check(s) failed; files kept in $T"; exit 1; fi

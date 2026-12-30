#!/usr/bin/env bash
# tests/smoke.sh — end-to-end check of the loop plumbing with stand-in
# agent CLIs (tests/mock-claude, mock-codex, mock-agy -> mock_agent.py)
# and a stand-in Rex (tests/mock-rex), so no AI calls are made.
# Usage: bash tests/smoke.sh [core|team|rex|code|browser]   (needs git, perl, python3)
# Without a part, all of them run in parallel, each in its own temporary folder.
set -euo pipefail
KIT=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if [ $# -eq 0 ]; then
  O=$(mktemp -d "${TMPDIR:-/tmp}/ailoop-smoke-out.XXXXXX")
  rc=0
  for part in core team rex code browser; do
    { prc=0; bash "$KIT/tests/smoke.sh" "$part" >"$O/$part" 2>&1 || prc=$?; echo "$prc" >"$O/$part.rc"; } &
  done
  wait
  for part in core team rex code browser; do
    cat "$O/$part"
    [ "$(cat "$O/$part.rc")" = 0 ] || { echo "PART FAILED: $part"; rc=1; }
  done
  rm -rf "$O"
  if [ "$rc" -eq 0 ]; then echo; echo "All parts passed."; fi
  exit "$rc"
fi
part=$1
case $part in core|team|rex|code|browser) ;; *) echo "unknown part '$part'"; exit 2 ;; esac
T=$(mktemp -d "${TMPDIR:-/tmp}/ailoop-smoke.XXXXXX")
fails=0
check() { if eval "$2"; then echo "  pass  $1"; else echo "  FAIL  $1"; fails=$((fails + 1)); fi; }

mkdir -p "$T/kit"
(cd "$KIT" && tar -cf - --exclude .git --exclude config/kit.env --exclude config/projects.list .) | (cd "$T/kit" && tar -xf -)
cat >"$T/kit/config/kit.env" <<EOF
PROJECTS_DIR="$T/my projects"
GIT_DATA_DIR="$T/git data"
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

if [ "$part" = core ]; then
echo "1. Default team (orchestrator claude; workers claude + agy; alternating)"
"$N" demo >/dev/null
cd "$T/my projects/demo"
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
check "agy gets the item when it revises a report" "grep -q 'Read A-002 in AGENDA.md again' '$T/last-revise-agy.prompt' && grep -q 'A-002 .*Second question' '$T/last-revise-agy.prompt'"
check "second item closed after two audits" "grep -q 'closed	A-002	pass r2' .loop/history.tsv"
check "follow-up question added" "grep -q 'parent:A-002' AGENDA.md"

check "the planner's done-when points are saved and audited" "grep -q '^2\\. It cites é sources' reviews/a-002-done-when.md && grep -q '^- 2\\. MET: It cites é sources (seen in the café code)' reviews/a-002-r2-review.md"
check "git data is kept apart from the project folder" "[ -f .git ] && [ -d '$T/git data/demo-loop.git/objects' ]"
check "a project can't reuse another one's git data" "! (cd '$T' && mv 'my projects/demo' demo-moved && '$N' demo >/dev/null 2>&1; rc=\$?; mv demo-moved 'my projects/demo'; exit \$rc)"
"$L" usage . >"$T/usage"; "$L" status . >"$T/st0"
check "tokens are recorded per agent" "grep -q 'Claude Code: .* in (74% cached).*at API prices' '$T/usage' && grep -q 'Gemini.*(28% cached)' '$T/usage' && grep -q '^Today: .*Claude Code' '$T/st0'"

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
fi

if [ "$part" = team ]; then
echo "2. Orchestrator agy (file blocks); workers codex + claude; fixed roles"
"$N" demo2 --orchestrator agy --workers codex,claude --roles fixed >/dev/null
cd "$T/my projects/demo2"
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

echo "2b. Usage limits and sign-in"
"$N" demo4 --workers claude,codex >/dev/null
cd "$T/my projects/demo4"
add_items "A-001 Only question"
"$L" approve . >/dev/null 2>&1
"$L" start demo4 >/dev/null 2>&1
for _ in 1 2 3 4; do MOCK_LIMIT=1 "$L" tick . >/dev/null 2>&1 || true; done
"$L" status . >"$T/st4"
check "a usage limit doesn't pause the project" "[ \"\$(cat .loop/status)\" = active ] && [ \"\$(cat .loop/failures 2>/dev/null || echo 0)\" = 0 ] && [ \"\$(grep -c waiting .loop/history.tsv)\" = 1 ] && grep -q 'Problem: .*usage limit.*resets 3pm' '$T/st4'"
"$L" tick . >/dev/null 2>&1
"$L" status . >"$T/st5"
check "it carries on once the limit is over" "grep -q 'closed	A-001	pass' .loop/history.tsv && ! grep -q Problem '$T/st5'"
MOCK_SIGNED_OUT=1 "$L" tick . >/dev/null 2>&1 || true
"$L" status . >"$T/st6"
check "a signed-out agent pauses at once and says so" "[ \"\$(cat .loop/status)\" = paused ] && grep -q 'Problem: .*sign in again' '$T/st6'"

echo "2c. Antigravity's fallback model"
"$N" demo5 --workers claude,agy --roles fixed >/dev/null
cd "$T/my projects/demo5"
add_items "A-001 Only question"
"$L" approve . >/dev/null 2>&1
"$L" start demo5 >/dev/null 2>&1
for _ in 1 2 3 4; do MOCK_AGY_LIMIT=both "$L" tick . >/dev/null 2>&1 || true; done
"$L" status . >"$T/st7"
check "a failing fallback still counts as waiting for the limit" "[ \"\$(cat .loop/status)\" = active ] && [ \"\$(cat .loop/failures 2>/dev/null || echo 0)\" = 0 ] && grep -q 'Problem: .*usage limit.*quota reached.*fallback .* failed too: model not available' '$T/st7'"
"$L" config AGY_FALLBACK_MODEL= >/dev/null
: >"$T/mock-agy-args.log"
MOCK_AGY_LIMIT=1 "$L" tick . >/dev/null 2>&1 || true
check "a blank fallback model turns it off" "[ -s '$T/mock-agy-args.log' ] && ! grep -q claude-opus '$T/mock-agy-args.log' && ! grep -q fallback .loop/history.tsv"
"$L" config AGY_FALLBACK_MODEL=claude-opus-5-5-high >/dev/null
MOCK_AGY_LIMIT=1 "$L" tick . >/dev/null 2>&1
"$L" usage . >"$T/usage5"
check "the fallback model audits when Gemini is at its limit" "grep -q 'closed	A-001	pass' .loop/history.tsv && grep -q 'fallback	A-001	auditor: claude-opus-5-5-high' .loop/history.tsv"
check "the audit names the model that did it" "grep -q 'Reviewer: claude-opus-5-5-high (Antigravity CLI), standing in for Gemini' reviews/a-001-r1-review.md && grep -q 'Antigravity fallback model: ' '$T/usage5'"
check "the next steps are told about the stand-in" "grep -q 'Gemini (Antigravity CLI), with claude-opus-5-5-high (Antigravity CLI) standing in' .loop/tmp/close.prompt"
"$N" demo6 --workers agy,claude --roles fixed >/dev/null
cd "$T/my projects/demo6"
add_items "A-001 Only question"
"$L" approve . >/dev/null 2>&1
MOCK_AGY_LIMIT=1 "$L" once . >/dev/null 2>&1
check "the fallback model writes reports too" "grep -q 'closed	A-001	pass' .loop/history.tsv && grep -q 'fallback	A-001	builder: ' .loop/history.tsv && [ -z \"\$(git status --porcelain)\" ]"
cd "$T/my projects/demo2"

echo "3. Settings"
check "loop set accepts a valid change" "'$L' set demo2 WORKER_B=agy >/dev/null && grep -q '^WORKER_B=agy' project.env"
check "loop set rejects an unknown agent" "! '$L' set demo2 WORKER_B=gpt >/dev/null 2>&1"
check "loop set rejects an unknown key" "! '$L' set demo2 FOO=1 >/dev/null 2>&1"
check "loop config rejects a bad heartbeat" "! '$L' config HEARTBEAT=cron >/dev/null 2>&1"
check "loop config rejects shell syntax" "! '$L' config 'EXPORT_DIR=\$(touch $T/pwned)' >/dev/null 2>&1 && [ ! -e '$T/pwned' ]"
check "loop config sets a value" "'$L' config NOTIFY=none >/dev/null && grep -q '^NOTIFY=\"none\"' '$T/kit/config/kit.env'"
"$N" elsewhere --in "$T/other place/new" --git-data "$T/other git" --no-github >/dev/null
check "a project can go in another folder, with its git data in a third" "[ -f '$T/other place/new/elsewhere/project.env' ] && [ -d '$T/other git/elsewhere-loop.git/objects' ]"
(cd / && "$L" status elsewhere >"$T/st8" && "$L" set elsewhere MAX_ROUNDS=2 >/dev/null && "$L" list >"$T/list8") || true
check "its name works from anywhere" "grep -q 'other place/new/elsewhere' '$T/st8' && grep -q '^MAX_ROUNDS=2' '$T/other place/new/elsewhere/project.env' && grep -q '^elsewhere .*draft' '$T/list8' && grep -q '^demo2 ' '$T/list8'"
check "a name can't be used twice" "! '$N' elsewhere >/dev/null 2>&1 && ! '$N' demo2 --in '$T/other place' >/dev/null 2>&1"
"$N" inside --in "$T/my projects" --git-data inside >/dev/null
check "git data can stay inside the project" "[ -d '$T/my projects/inside/.git' ] && [ \"\$('$L' list | grep -c '^inside ')\" = 1 ]"
check "a project can't go inside the kit" "! '$N' nope --in '$T/kit/sub' >/dev/null 2>&1 && [ ! -e '$T/kit/sub' ]"
check "bad locations are refused" "! '$N' nope --github 'a b' >/dev/null 2>&1 && ! '$N' nope --in ../x >/dev/null 2>&1 && ! '$N' nope --git-data '' >/dev/null 2>&1 && [ ! -e '$T/my projects/nope' ]"
check "loop doctor runs" "'$L' doctor >/dev/null"
fi

if [ "$part" = rex ]; then
echo "4. Rex heartbeat"
"$N" demo3 >/dev/null
cd "$T/my projects/demo3"
add_items "A-001 Question that blocks"
"$L" approve . >/dev/null 2>&1
"$L" start demo3 >/dev/null 2>&1
check "loop start opens the Rex session" "grep -q '^new loop-demo3' '$T/rex.log'"
check "session has heartbeat and worker panes" "grep -q 'label heartbeat.*bash -lc' '$T/rex.log' && grep -q 'label worker-a' '$T/rex.log' && grep -q 'label worker-b' '$T/rex.log'"
check "session has the live view" "grep -q 'label loop-watch.* watch ' '$T/rex.log'"
check "status is active" "[ \"\$(cat .loop/status)\" = active ]"
MOCK_BLOCK_ITEM=A-001 LOOP_RUN_MAX_TICKS=1 LOOP_RUN_POLL_SEC=0 REX_STATUS_OUT="$T/osc.txt" \
  "$L" run demo3 >"$T/run.out" 2>&1
check "heartbeat reported work to Rex" "grep -q '7501;state=working' '$T/osc.txt'"
check "heartbeat reported a question for you" "grep -q '7501;state=blocked:kind=question' '$T/osc.txt' && grep -q 'question(s) for you (D-001)' '$T/run.out'"
check "heartbeat cleaned up its pid file" "[ ! -f .loop/run.pid ]"
"$L" stop demo3 >/dev/null 2>&1
check "loop stop pauses" "[ \"\$(cat .loop/status)\" = paused ]"
fi

if [ "$part" = code ]; then
echo "5. Code project (supervised)"
git init -q -b main --separate-git-dir "$T/app.git" "$T/my app"
git -C "$T/my app" config core.worktree "$T/my app"
echo original >"$T/my app/app.txt"
git -C "$T/my app" add -A
git -C "$T/my app" commit -qm "app"
git init -q --bare "$T/remote.git"
git -C "$T/my app" remote add origin "$T/remote.git"
echo "my unsaved work" >"$T/my app/notes.txt"
mkdir -p "$T/bin"
printf '#!/bin/sh\necho "$@" >>"%s/gh.log"\n' "$T" >"$T/bin/gh"
chmod +x "$T/bin/gh"
W="$T/my projects/apploop/worktree"
check "code project needs a repo" "! '$N' nope --type code >/dev/null 2>&1"
check "a custom AGY_CMD can't be the only builder" "! AGY_CMD=cat '$N' nope --type code --repo '$T/my app' --workers agy,agy >/dev/null 2>&1"
HOME="$T" "$N" homeloop --type code --repo "$T/my app" >/dev/null
check "paths in the home folder are written with ~ (works on a Mac with another user name)" "grep -q '^REPO=~/my app\$' '$T/my projects/homeloop/project.env' && grep -qF '\"\$HOME/kit/bin/loop\"' '$T/my projects/homeloop/AGENTS.md' && grep -qF '(kit: \`~/kit\`)' '$T/my projects/homeloop/AGENTS.md'"
HOME="$T" "$L" status "$T/my projects/homeloop" >"$T/st-home" 2>&1 || true
check "a ~ path in REPO is found" "grep -q '^App: *[/].*/my app (base main)' '$T/st-home'"
rm -rf "$T/my projects/homeloop"
"$N" apploop --type code --repo "$T/my app" --roles alternate --check "grep -q fixed app.txt" --setup "touch setup-ran" >/dev/null
cd "$T/my projects/apploop"
add_items "A-001 Fix the app" "A-002 Another"
"$L" approve . >/dev/null 2>&1
check "unattended runs refused" "! '$L' once . >/dev/null 2>&1 && ! '$L' start apploop >/dev/null 2>&1 && ! '$L' tick . >/dev/null 2>&1"
"$L" set-current . A-001 reports/a-001-fix.md --done-when 'It works' >/dev/null 2>&1
check "item gets its own branch and copy" "[ \"\$(git -C '$W' rev-parse --abbrev-ref HEAD)\" = loop/apploop-a-001 ]"
MOCK_BLOCK_ITEM=A-001 "$L" build . >"$T/build1.out" 2>/dev/null
check "a major decision blocks the builder" "grep -q 'AUTHOR_STATUS=BLOCKED D-001' '$T/build1.out'"
"$L" build . >"$T/build1.out" 2>/dev/null
check "failing checks reported" "grep -q 'CHECKS=fail' '$T/build1.out'"
check "dependency change flagged for the user" "grep -q 'NEEDS_OK=.*package.json' '$T/build1.out'"
check "agent can't change the check command" "[ \"\$(grep -c '^CHECK_CMD=' project.env)\" = 1 ] && grep -q '^CHECK_CMD=grep' project.env"
MOCK_ALWAYS_PASS=1 MOCK_STRAY_AUDIT=1 "$L" review . >"$T/review1.out" 2>/dev/null
check "failed checks override the auditor's PASS" "grep -q 'VERDICT=REVISE' '$T/review1.out'"
check "the other worker audited the diff" "grep -q 'REVIEWER=Codex' '$T/review1.out' && grep -q '^+broken' '$T/last-audit.prompt'"
check "auditor's stray edit removed" "[ \"\$(cat '$W/app.txt')\" = broken ]"
check "can't close as pass without a PASS" "! '$L' finish-item . pass >/dev/null 2>&1"
check "can't open a PR before closing" "! PATH='$T/bin:$PATH' '$L' pr . A-001 'Fix' >/dev/null 2>&1"
check "a build that can't be fixed isn't retried for ever" "grep -q 'FIXES=1' '$T/build1.out' && grep -q 'changed no code' .loop/loop.log"
"$L" done-when . "It works" "It is blue" >/dev/null
MOCK_TAMPER=reviews/a-001-done-when.md "$L" build . --note "Use the blue button" >"$T/build2.out" 2>/dev/null
check "a code revision sends the builder back to the item" "grep -q 'Read A-001 in AGENDA.md again' '$T/last-revise-claude.prompt'"
check "the builder can't rewrite the done-when list" "grep -q '^2\\. It is blue' reviews/a-001-done-when.md && grep -q '^2\\. It is blue' '$T/last-revise-claude.prompt' && ! grep -q 'anything goes' reviews/a-001-done-when.md"
cp .loop/current "$T/current"
MOCK_ALWAYS_PASS=1 MOCK_UNMET=2 "$L" review . >"$T/unmet.out" 2>/dev/null
check "an unmet done-when point overrides the auditor's PASS" "grep -q 'VERDICT=REVISE' '$T/unmet.out' && grep -q 'DONE_WHEN=2. NOT MET' '$T/unmet.out' && grep -q 'DONE_WHEN=1. MET' '$T/unmet.out'"
cp "$T/current" .loop/current
"$L" review . >"$T/review2.out" 2>/dev/null
check "auditor sees the user's direction" "grep -q 'Use the blue button' '$T/last-audit.prompt'"
check "fixed, checked and passed in round 2" "grep -q 'CHECKS=pass' '$T/build2.out' && grep -q 'VERDICT=PASS' '$T/review2.out'"
"$L" finish-item . pass >/dev/null 2>&1
PATH="$T/bin:$PATH" "$L" pr . A-001 "Fix the app" >/dev/null 2>&1
check "PR opened from the pushed branch" "grep -q 'pr create --head loop/apploop-a-001 --base main' '$T/gh.log' && git -C '$T/remote.git' show-ref -q loop/apploop-a-001"
check "an item needs a done-when list" "! '$L' set-current . A-003 reports/a-003-x.md >'$T/nodone' 2>&1 && grep -q 'say when A-003 is done' '$T/nodone'"
"$L" set-current . A-002 reports/a-002-more.md --done-when 'It works' >/dev/null 2>&1
check "next item starts clean from the base, roles swapped" "[ \"\$(cat '$W/app.txt')\" = original ] && grep -q 'BUILDER=B' .loop/current"
MOCK_CODEX_FAIL=1 "$L" build . >/dev/null 2>&1 || true
check "a failed codex run is reported as a failure" "grep -q \"Codex: 'A-002 r1: drafting' failed\" .loop/loop.log"

MOCK_FIX=2 "$L" build . >"$T/fix.out" 2>/dev/null
check "failed checks go back to the builder before the audit" "grep -q 'CHECKS=pass' '$T/fix.out' && grep -q 'FIXES=2' '$T/fix.out' && grep -q 'RESULT: fail' '$T/last-fix.prompt' && grep -q '^ROUND=0' .loop/current"
MOCK_ALWAYS_PASS=1 "$L" review . >"$T/fixrev.out" 2>/dev/null
check "the auditor sees what failed before the fix" "grep -q '## Before the fix' '$T/last-audit.prompt' && grep -q 'VERDICT=PASS' '$T/fixrev.out'"
"$L" finish-item . pass >/dev/null 2>&1
"$L" set apploop CHECK_CMD="no-such-command-here" >/dev/null
perl -0pi -e "s/## Queue\\n/## Queue\\n- [ ] A-003 | p:9 | depth:0 | parent:- | More\\n/" AGENDA.md
"$L" set-current . A-003 reports/a-003-x.md --done-when 'It works' >/dev/null 2>&1
"$L" build . >"$T/nocmd.out" 2>/dev/null
check "a check that can't run here isn't sent to the builder" "grep -q 'CHECKS=fail' '$T/nocmd.out' && grep -q 'FIXES=0' '$T/nocmd.out'"

"$N" agyloop --type code --repo "$T/my app" --workers agy,claude --check "grep -q fixed app.txt" >/dev/null
cd "$T/my projects/agyloop"
add_items "A-001 Fix the app"
"$L" approve . >/dev/null 2>&1
check "a code project without a building mode asks for each item" "grep -q '^ROLES=ask' project.env && ! '$L' set-current . A-001 reports/a-001-fix.md >'$T/ask.out' 2>&1 && grep -q 'ask the user who builds A-001' '$T/ask.out' && [ ! -s .loop/current ]"
check "status says how items are built" "'$L' status . >'$T/st1' && '$L' status apploop >'$T/st2' && grep -q 'Mode: .*you choose the builder' '$T/st1' && grep -q 'Mode: .*take turns; next: Codex builds, Claude Code audits' '$T/st2'"
"$L" set-current . A-001 reports/a-001-fix.md --builder A --done-when 'It works' >/dev/null 2>&1
: >"$T/agy-rules.log"
MOCK_AGY_OLD=1 "$L" build . >/dev/null 2>&1 || true
check "an agy that can't be limited is refused" "[ ! -s '$T/agy-rules.log' ] && grep -q 'no --settings option' .loop/loop.log"
MOCK_AGY_DENIED=1 "$L" build . >/dev/null 2>&1 || true
check "a denied agy run fails without a retry" "[ \"\$(wc -l <'$T/agy-rules.log' | tr -d ' ')\" = 1 ] && grep -q 'tried something this step' .loop/loop.log"
"$L" build . >/dev/null 2>&1
check "agy builds code itself" "grep -q 'built by agy' reports/a-001-fix.md && [ \"\$(cat worktree/app.txt)\" = broken ]"
check "agy may only write in the project, not its settings" "tail -n 1 '$T/agy-rules.log' | grep -q '\"allow\": \\[\"write_file(.*/my projects/agyloop)\"' && tail -n 1 '$T/agy-rules.log' | grep -q 'deny.*agyloop/project.env.*agyloop/worktree/.git'"
MOCK_WATCH="$L" "$L" review . >/dev/null 2>&1
check "live view shows the auditor at work" "grep -q 'auditing' '$T/watch-claude.txt' && grep -q 'Claude Code: A-001 r1: auditing' '$T/watch-claude.txt' && grep -q 'A-001  Fix the app' '$T/watch-claude.txt'"
MOCK_WATCH="$L" "$L" build . >"$T/agy2.out" 2>/dev/null
check "live view shows the revision and round 1's result" "grep -q 'revising' '$T/watch-agy.txt' && grep -q 'Round 1 .*✗ checks .*✗ audit: 1 to fix' '$T/watch-agy.txt' && grep -q 'round 2 of 3' '$T/watch-agy.txt'"
check "live view goes quiet after the step" "[ ! -e .loop/tmp/activity ] && '$L' watch . --once | grep -q 'The orchestrator has the next step'"
printf 'WHO=A\nWHAT=stuck\nSTART=1\nPID=99999999\n' >.loop/tmp/activity
check "live view ignores a step whose loop has died" "! '$L' watch . --once | grep -q stuck"
rm -f .loop/tmp/activity
check "live view animates, stops on a signal and restores the terminal" "python3 '$KIT/tests/watch_pty.py' '$L' ."
REX_BLOCK=block-1 "$L" watch . --pane >/dev/null
check "live view opens beside the orchestrator in Rex" "grep -q '^split -b block-1 --split right .*--focus=false.* watch ' '$T/rex.log'"
check "outside Rex it says how to open it" "'$L' watch . --pane | grep -q 'another terminal'"
check "agy revises code after the audit" "grep -q 'CHECKS=pass' '$T/agy2.out' && [ -s reviews/a-001-r1-response.md ]"
"$L" set agyloop WORKER_A=claude >/dev/null && "$L" set agyloop WORKER_B=agy >/dev/null
"$L" review . >"$T/agyrev.out" 2>/dev/null
check "agy audits without write access" "grep -q 'VERDICT=PASS' '$T/agyrev.out' && tail -n 1 '$T/agy-rules.log' | grep -q '\"allow\": \\[\\], \"deny\": \\[\"write_file(\\*)\"'"
"$L" finish-item . pass >/dev/null 2>&1
perl -0pi -e "s/## Queue\\n/## Queue\\n- [ ] A-002 | p:9 | depth:0 | parent:- | Audit only\\n/" AGENDA.md
"$L" set-current . A-002 reports/a-002-audit.md --builder A --done-when 'The note lists the findings' >/dev/null 2>&1
MOCK_NO_CODE=1 "$L" build . >/dev/null 2>&1
MOCK_ALWAYS_PASS=1 "$L" review . >"$T/nocode.out" 2>/dev/null
check "a findings-only item with no code changes is audited" "grep -q '^REVIEWER=' '$T/nocode.out' && grep -q 'changes no code, so the change note is the deliverable' '$T/last-audit.prompt' && grep -q 'findings-only item' .loop/loop.log"
cd "$T/my projects/apploop"
check "the user's own checkout is untouched" "[ \"\$(cat '$T/my app/app.txt')\" = original ] && [ \"\$(git -C '$T/my app' status --porcelain)\" = '?? notes.txt' ] && [ \"\$(git -C '$T/my app' rev-parse --abbrev-ref HEAD)\" = main ]"
check "clean tree" "[ -z \"\$(git status --porcelain)\" ]"
fi

if [ "$part" = browser ]; then
echo "6. Browser tests (real Chrome)"
if ! command -v node >/dev/null 2>&1 || ! node "$KIT/lib/browser.mjs" --find >/dev/null; then
  echo "  SKIPPED  Chrome or Node isn't installed, so browser tests were not checked"
else
  B="$KIT/lib/browser.mjs"
  F="$KIT/tests/browser-app"
  port=$((20000 + $$ % 20000))
  node "$B" --root "$F" --page index.html --out "$T/shots" >"$T/good" 2>&1 & p1=$!
  node "$B" --root "$F" --page broken.html --out "$T/shots2" >"$T/broken" 2>&1 & p2=$!
  node "$B" --root "$F" --page "http://localhost:$port/index.html" --serve "python3 -m http.server $port" --out "$T/shots3" >"$T/served" 2>&1 & p3=$!
  r1=0; r2=0; r3=0; wait $p1 || r1=$?; wait $p2 || r2=$?; wait $p3 || r3=$?
  check "a working page passes, with typing, clicks, hover, keys and files" "[ $r1 = 0 ] && grep -q '^4 passed, 0 failed' '$T/good' && [ -s '$T/shots/desktop.png' ] && [ -s '$T/shots/phone.png' ]"
  check "script errors and missing files fail" "[ $r2 = 1 ] && grep -q 'nope is not defined' '$T/broken' && grep -q 'Failed to load.*gone.js' '$T/broken'"
  check "an app with a server is started, tested and stopped" "[ $r3 = 0 ] && ! python3 -c 'import socket; socket.create_connection((\"127.0.0.1\", $port), 1)' 2>/dev/null"
  python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 & p4=$!
  sleep 1
  check "refuses to test something else on the same port" "! node '$B' --root '$F' --page http://localhost:$port/ --serve true --out '$T/x' >'$T/busy' && grep -q 'already running' '$T/busy'"
  kill $p4
  check "no Chrome fails, never skips" "! CHROME_BIN=/nonexistent node '$B' --root '$F' --page index.html --out '$T/x' >'$T/nochrome' && grep -q 'Chrome was not found' '$T/nochrome'"

  git init -q -b main "$T/webapp"
  echo original >"$T/webapp/app.txt"
  cp "$F/index.html" "$T/webapp/"
  git -C "$T/webapp" add -A
  git -C "$T/webapp" commit -qm app
  check "outside addresses are refused" "! '$N' nope --type code --repo '$T/webapp' --browser-page https://example.com/ >/dev/null 2>&1"
  "$N" webloop --type code --repo "$T/webapp" --roles fixed --check true --browser-page index.html >/dev/null
  cd "$T/my projects/webloop"
  add_items "A-001 Fix the page"
  "$L" approve . >/dev/null 2>&1
  "$L" set-current . A-001 reports/a-001-page.md --done-when 'It works' >/dev/null 2>&1
  MOCK_BROWSER_TEST=fail MOCK_ALWAYS_PASS=1 "$L" build . >"$T/wb1" 2>/dev/null
  check "a failing browser test fails the round" "grep -q 'CHECKS=fail' '$T/wb1' && grep -q 'FAILED  a.test.mjs: shows the greeting' reviews/a-001-r1-checks.md"
  "$L" review . >"$T/wr1" 2>/dev/null
  check "the auditor sees the browser results" "grep -q 'Browser tests (index.html)' '$T/last-audit.prompt' && grep -q 'VERDICT=REVISE' '$T/wr1'"
  "$L" build . >"$T/wb2" 2>/dev/null
  check "the builder is told how to write them" "grep -q 'page.expectText' '$T/last-revise-claude.prompt' && grep -q 'headless Chrome (index.html)' '$T/last-revise-claude.prompt'"
  check "a fixed page passes" "grep -q 'CHECKS=pass' '$T/wb2' && '$L' browser . >'$T/man' && grep -q '3 passed, 0 failed' '$T/man'"
fi
fi

echo
if [ "$fails" -eq 0 ]; then echo "All checks passed."; [ -n "${KEEP:-}" ] || rm -rf "$T"; else echo "$fails check(s) failed; files kept in $T"; exit 1; fi

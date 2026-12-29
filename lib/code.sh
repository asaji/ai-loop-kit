# lib/code.sh — code projects (TYPE=code in project.env): the workers build
# and audit changes to an existing app repo instead of writing reports.
# Sourced by bin/loop after lib/agents.sh. bash 3.2 compatible.
#
# The loop's own files stay in the project folder $P. The app (REPO) is
# only touched through a git worktree at $P/worktree (git-ignored), on one
# branch per item, so the user's own checkout is never changed. The loop,
# not the agents, commits there and runs CHECK_CMD.

is_code() { [ "${TYPE:-research}" = code ]; }

item_branch() { printf 'loop/%s-%s' "$(slugify "$PNAME")" "$(lc "$1")"; }
direction_file() { printf 'reviews/%s-r%s-direction.md' "$(lc "$1")" "$2"; } # item round
checks_file() { printf 'reviews/%s-r%s-checks.md' "$(lc "$1")" "$2"; } # item round

# Git in the worktree. Hooks are off: they can live in the app's files,
# which the agents edit, and would run outside any sandbox.
wt_git() { git -C "$P/worktree" -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"; }
repo_git() { git -C "$REPO" -c core.hooksPath=/dev/null "$@"; }

wt_dirty() { [ -n "$(wt_git status --porcelain)" ]; }

# Settings that end up in a shell or a path: one line, and nothing that
# project.env's simple KEY=value format would mangle.
code_setting_valid() { # value
  case $1 in *'"'*|*'\'*|*'#'*|*"
"*) return 1 ;; esac
}

# With the project in iCloud, the app's copy (dependencies included) must
# not sync: it is large, changes constantly and is already in git. iCloud
# skips a folder that has this attribute; the folder has to exist first.
worktree_no_sync() {
  is_macos && in_cloud_folder "$P" || return 0
  mkdir -p "$P/worktree"
  xattr -w 'com.apple.fileprovider.ignore#P' 1 "$P/worktree" 2>/dev/null ||
    log "Couldn't keep worktree/ out of the cloud sync; it may upload the app's copy."
}

# Make sure $P/worktree is on the item's branch, creating both if needed.
code_ensure_worktree() { # item
  local branch wt="$P/worktree"
  branch=$(item_branch "$1")
  repo_git rev-parse --git-dir >/dev/null 2>&1 || { log "REPO is not a git repo: $REPO"; return 1; }
  if [ -e "$wt/.git" ]; then
    # Made where the app lived at another path (another Mac): relink it.
    wt_git rev-parse --git-dir >/dev/null 2>&1 || repo_git worktree repair "$wt" >/dev/null 2>&1 || true
    if [ "$(wt_git rev-parse --abbrev-ref HEAD 2>/dev/null)" = "$branch" ]; then return 0; fi
    if wt_dirty; then log "$wt has uncommitted changes; commit or remove them first."; return 1; fi
    repo_git worktree remove --force "$wt" || return 1
  fi
  repo_git worktree prune
  worktree_no_sync
  if repo_git show-ref --verify --quiet "refs/heads/$branch"; then
    log "Continuing on the existing branch $branch."
    repo_git worktree add -q "$wt" "$branch" || return 1
  else
    repo_git worktree add -q -b "$branch" "$wt" "$BASE_BRANCH" || return 1
  fi
  if [ -n "$SETUP_CMD" ]; then
    log "Setup: $SETUP_CMD"
    if ! code_run "$SETUP_CMD" "$P/.loop/tmp/setup.out"; then
      log "SETUP_CMD failed (see .loop/tmp/setup.out)."
      # Remove it so the next attempt runs the setup again.
      repo_git worktree remove --force "$wt" || true
      return 1
    fi
    code_discard_strays setup
  fi
}

code_run() { # command out-file
  (cd "$P/worktree" && CI=1 with_timeout "$CHECK_TIMEOUT_SEC" bash -c "$1" </dev/null >"$2" 2>&1)
}

# Undo anything left uncommitted in the worktree (by a check, or by an
# auditor, which should only read). A patch is kept in .loop/tmp.
code_discard_strays() { # step
  [ -e "$P/worktree/.git" ] || return 0
  wt_dirty || return 0
  wt_git add -A
  wt_git diff --cached --binary >"$P/.loop/tmp/stray-$1.patch" || true
  wt_git reset -q --hard
  log "$1 left changes in the app's working copy; removed them (kept in .loop/tmp/stray-$1.patch)."
}

code_commit() { # message
  wt_git add -A
  wt_git diff --cached --quiet || wt_git commit -q -m "$1"
}

code_base() { wt_git merge-base "$BASE_BRANCH" HEAD; }

code_has_changes() { ! wt_git diff --quiet "$(code_base)" HEAD; }

# Changed files that usually mean a decision for the user: dependencies,
# database, CI/deployment, access control, secrets, and deleted tests.
code_sensitive_files() {
  local base
  base=$(code_base)
  {
    wt_git -c core.quotePath=false diff --no-renames --name-only "$base" HEAD |
      grep -Ei '(^|/)(package(-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|bun\.lockb?|requirements[^/]*\.txt|pyproject\.toml|poetry\.lock|uv\.lock|Pipfile(\.lock)?|Gemfile(\.lock)?|go\.(mod|sum)|Cargo\.(toml|lock)|Podfile(\.lock)?|Package\.(swift|resolved)|Dockerfile|docker-compose[^/]*|fly\.toml|vercel\.json|netlify\.toml|firebase\.json|[^/]*\.rules|\.env[^/]*|[^/]*\.entitlements|schema\.[^/]+)$|(^|/)(\.github|\.gitlab|\.circleci|migrations?|terraform|auth|security)/|\.(sql|tf|pem|key)$' || true
    wt_git -c core.quotePath=false diff --no-renames --diff-filter=D --name-only "$base" HEAD |
      grep -Ei '(test|spec)' | sed 's/$/ (deleted test)/' || true
  } | LC_ALL=C sort -u
}

# Browser tests (lib/browser.mjs), when BROWSER_PAGE is set.
browser_page_valid() { # value
  case $1 in
    '') return 0 ;;
    http://localhost/*|http://localhost:[0-9]*|http://127.0.0.1/*|http://127.0.0.1:[0-9]*) return 0 ;;
    /*|*..*|*://*) return 1 ;;
  esac
}

browser_node() {
  PATH="$PATH:/opt/homebrew/bin:/usr/local/bin" command -v node
}

code_browser() { # out-file name
  local node
  if ! node=$(browser_node) || ! "$node" -e 'process.exit(parseInt(process.versions.node) >= 20 ? 0 : 1)'; then
    printf 'FAILED  Browser tests need Node 20 or newer, and it was not found.\n' >"$1"
    return 2
  fi
  (cd "$P/worktree" && export CHROME_BIN && with_timeout "$CHECK_TIMEOUT_SEC" "$node" "$KIT_HOME/lib/browser.mjs" \
    --root "$P/worktree" --page "$BROWSER_PAGE" --serve "$BROWSER_SERVE" --out "$P/.loop/tmp/browser" --name "$2" \
    </dev/null >"$1" 2>&1)
}

# Run CHECK_CMD and the browser tests on the committed work and write the
# result file for the auditor and the builder. The last RESULT line is what
# the loop trusts. CHECKS_SETUP_PROBLEM is set when the checks couldn't run
# properly here (command not found, no Chrome): nothing the builder can fix.
code_checks() { # item round [fix-attempts]
  local f out="$P/.loop/tmp/checks.out" bout="$P/.loop/tmp/browser.out" result rc
  CHECKS_SETUP_PROBLEM=""
  f="$P/$(checks_file "$1" "$2")"
  if [ -z "$CHECK_CMD" ]; then
    result=none
    printf 'No CHECK_CMD is set for this project, so nothing was tested.\n' >"$out"
  else
    log "Checks: $CHECK_CMD"
    activity checks "running the checks"
    rc=0
    code_run "$CHECK_CMD" "$out" || rc=$?
    if [ "$rc" -eq 0 ]; then result=pass; else result=fail; fi
    case $rc in 126|127) CHECKS_SETUP_PROBLEM=1 ;; esac
    activity_clear
    code_discard_strays checks
  fi
  if [ -n "$BROWSER_PAGE" ]; then
    log "Browser tests: $BROWSER_PAGE"
    activity checks "running the browser tests"
    rc=0
    code_browser "$bout" "$(lc "$1")-r$2" || rc=$?
    if [ "$rc" -eq 0 ]; then
      if [ "$result" = none ]; then result=pass; fi
    else
      result=fail
      if [ "$rc" -eq 2 ]; then CHECKS_SETUP_PROBLEM=1; fi
    fi
    activity_clear
    code_discard_strays browser
  fi
  {
    printf '# Checks — %s, round %s\n\nRun by the loop (not by an agent) at commit %s, %s.\nCommand: %s\n\n' \
      "$1" "$2" "$(wt_git rev-parse --short HEAD)" "$(date '+%Y-%m-%d %H:%M')" "${CHECK_CMD:-(none)}"
    printf 'Last part of the output:\n\n'
    strip_ansi <"$out" | tail -c 8000 | sed 's/^/    /'
    if [ -n "$BROWSER_PAGE" ]; then
      printf '\n\n## Browser tests (%s)\n\n' "$BROWSER_PAGE"
      strip_ansi <"$bout" | tail -c 8000 | sed 's/^/    /'
    fi
    if [ "${3:-0}" -gt 0 ]; then
      printf '\n\n## Before the fix\n\nThe checks failed after the build, and the builder had %s attempt(s) to fix that. The first result:\n\n' "$3"
      sed -n '/^Last part of the output:/,$p' "$P/.loop/tmp/first-checks.md" | sed -e 1d -e '/^RESULT: /d' | tail -c 3000 | sed 's/^ \{0,4\}/    /'
    fi
    printf '\n\nRESULT: %s\n' "$result"
  } >"$f"
  log "Checks: $result"
}

# loop browser: the browser tests alone, on the current copy of the app.
cmd_browser() {
  local rc=0
  resolve_project "${1:-.}"
  is_code || die "browser tests are for code projects"
  [ -n "$BROWSER_PAGE" ] || die "no page set. For example: loop set $PNAME BROWSER_PAGE=index.html"
  [ -e "$P/worktree/.git" ] || die "there is no copy of the app yet (loop set-current first)"
  ! wt_dirty || die "the loop's copy has uncommitted changes; wait for the build to finish"
  code_browser "$P/.loop/tmp/browser.out" manual || rc=1
  cat "$P/.loop/tmp/browser.out"
  code_discard_strays browser
  return "$rc"
}

code_checks_result() { # item round
  local r
  r=$(sed -n 's/^RESULT: //p' "$P/$(checks_file "$1" "$2")" 2>/dev/null | tail -n 1)
  printf '%s' "${r:-missing}"
}

# Keep the user's direction for a round (loop build --note), so the auditor
# can tell what the user asked for. Written after the builder has finished,
# so the builder can't supply its own.
code_record_direction() { # item round direction
  local f
  f="$P/$(direction_file "$1" "$2")"
  rm -f "$f"
  [ -n "$3" ] || return 0
  printf '# Direction from the user — %s, round %s\n\n%s\n' "$1" "$2" "$3" >"$f"
}

# The change under audit, for the auditor's prompt.
code_embed_change() { # item round
  local base max=200000 size s r=1
  base=$(code_base)
  s=$(code_sensitive_files)
  while [ "$r" -le "$2" ]; do
    embed "$(direction_file "$1" "$r")"
    r=$((r + 1))
  done
  embed "$(checks_file "$1" "$2")"
  printf '\n# Files the loop flagged as possibly needing the user'"'"'s approval\n%s\n' "${s:-None.}"
  printf '\n# Changed files\n'
  wt_git diff --stat=160 "$base" HEAD
  size=$(wt_git diff "$base" HEAD | wc -c | tr -d ' ')
  printf '\n===== DIFF against %s =====\n' "$BASE_BRANCH"
  # perl reads to the end, so git never gets a broken pipe under pipefail.
  wt_git diff "$base" HEAD | MAX=$max perl -0777 -ne 'print substr($_, 0, $ENV{MAX})'
  printf '\n===== END DIFF =====\n'
  if [ "$size" -gt "$max" ]; then
    printf 'The diff was cut at %s of %s bytes. Read the remaining changed files in worktree/; if you cannot, say which you did not audit and use VERDICT: REVISE.\n' "$max" "$size"
  fi
}

# project.env holds commands the loop runs, .git (when the git data is kept
# elsewhere) and worktree/.git say which repo the loop commits to, and the
# done-when list is what the work is judged by. Agents may change none of
# them: they are put back after every agent run.
code_guard_save() {
  GUARD_DONE_FILE=$(cur_get ITEM)
  if [ -n "$GUARD_DONE_FILE" ]; then
    GUARD_DONE_FILE="$P/$(done_when_file "$GUARD_DONE_FILE")"
    GUARD_DONE=$(cat "$GUARD_DONE_FILE" 2>/dev/null || true)
  fi
  GUARD_LINK=""
  if [ -f "$P/.git" ]; then GUARD_LINK=$(cat "$P/.git"); fi
  is_code || return 0
  GUARD_ENV=$(cat "$P/project.env")
  GUARD_GIT=$(cat "$P/worktree/.git" 2>/dev/null || true)
}

code_guard_restore() {
  if [ -n "$GUARD_DONE_FILE" ] && [ -n "$GUARD_DONE" ] && [ "$(cat "$GUARD_DONE_FILE" 2>/dev/null)" != "$GUARD_DONE" ]; then
    rm -f "$GUARD_DONE_FILE"
    printf '%s\n' "$GUARD_DONE" >"$GUARD_DONE_FILE"
    log "The item's done-when list was changed during an agent step; restored it."
  fi
  if [ -n "$GUARD_LINK" ] && [ "$(cat "$P/.git" 2>/dev/null)" != "$GUARD_LINK" ]; then
    rm -rf "$P/.git"
    printf '%s\n' "$GUARD_LINK" >"$P/.git"
    log ".git was changed during an agent step; restored it."
  fi
  is_code || return 0
  if [ -L "$P/project.env" ] || [ "$(cat "$P/project.env" 2>/dev/null)" != "$GUARD_ENV" ]; then
    rm -f "$P/project.env"
    printf '%s\n' "$GUARD_ENV" >"$P/project.env"
    log "project.env was changed during an agent step; restored it."
  fi
  if [ -n "$GUARD_GIT" ]; then
    if [ -L "$P/worktree/.git" ] || [ "$(cat "$P/worktree/.git" 2>/dev/null)" != "$GUARD_GIT" ]; then
      rm -rf "$P/worktree/.git"
      printf '%s\n' "$GUARD_GIT" >"$P/worktree/.git"
      log "worktree/.git was changed during an agent step; restored it."
    fi
  fi
}

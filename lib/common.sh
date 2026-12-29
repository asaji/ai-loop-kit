# lib/common.sh — shared helpers for ai-loop-kit.
# Written for the bash 3.2 that ships with macOS: no associative arrays,
# no ${var,,}, no mapfile, no `sed -i` (BSD and GNU differ), and empty
# arrays are always expanded as ${a[@]+"${a[@]}"} so `set -u` is safe.

# ---------------------------------------------------------------- config ---

kit_load_config() {
  KIT_CONFIG="$KIT_HOME/config/kit.env"
  if [ ! -f "$KIT_CONFIG" ]; then
    KIT_CONFIG="$KIT_HOME/config/kit.env.example"
  fi
  # kit.env is yours (the AIs only change it through `loop config`, which
  # validates every value), so it is sourced.
  # shellcheck disable=SC1090
  . "$KIT_CONFIG"

  : "${PROJECTS_DIR:=$HOME/ai-projects}"
  : "${GIT_DATA_DIR:=}"
  # Paths may start with ~/ so one settings file works on Macs whose user
  # names differ (kit.env quotes them, so the shell doesn't expand ~).
  PROJECTS_DIR=$(expand_home "$PROJECTS_DIR")
  GIT_DATA_DIR=$(expand_home "$GIT_DATA_DIR")

  # Agents. Older kit.env files used AUTHOR_* / REVIEW_* names; they still work.
  : "${CLAUDE_BIN:=claude}"
  : "${CLAUDE_MODEL:=${AUTHOR_MODEL:-}}"
  : "${CLAUDE_LABEL:=${AUTHOR_LABEL:-Claude Code}}"
  : "${CLAUDE_MAX_TURNS:=${AUTHOR_MAX_TURNS:-60}}"
  : "${CLAUDE_ALLOWED_TOOLS:=Read,Write,Edit,Glob,Grep,WebSearch,WebFetch}"
  : "${CLAUDE_READ_TOOLS:=Read,Glob,Grep,WebSearch,WebFetch}"
  : "${CODEX_BIN:=codex}"
  : "${CODEX_MODEL:=}"
  : "${CODEX_LABEL:=Codex}"
  : "${CODEX_EXTRA_ARGS:=}"
  : "${AGY_BIN:=agy}"
  : "${CHROME_BIN:=}"
  : "${AGY_MODEL_ARGS:=${REVIEW_MODEL_ARGS:-}}"
  : "${AGY_EXTRA_ARGS:=}"
  # No colon: AGY_FALLBACK_MODEL="" turns the fallback off.
  : "${AGY_FALLBACK_MODEL=claude-opus-5-5-high}"
  : "${AGY_LABEL:=${REVIEW_MODEL:-Gemini (Antigravity CLI)}}"
  : "${AGY_CMD:=${REVIEW_CMD:-}}"
  : "${STEP_TIMEOUT_SEC:=${AUTHOR_TIMEOUT_SEC:-2400}}"
  : "${REVIEW_TIMEOUT_SEC:=1200}"
  : "${DEFAULT_ORCHESTRATOR:=claude}"
  : "${DEFAULT_WORKERS:=claude,agy}"

  # Heartbeat: rex | launchd | terminal
  : "${HEARTBEAT:=rex}"
  : "${REX_BIN:=rex}"

  # Notifications. An older kit.env without NOTIFY but with a topic keeps ntfy on.
  : "${NTFY_SERVER:=https://ntfy.sh}"
  : "${NTFY_TOPIC:=}"
  if [ -z "${NOTIFY:-}" ]; then
    if [ -n "$NTFY_TOPIC" ]; then NOTIFY=ntfy; else NOTIFY=none; fi
  fi
  : "${NTFY_DETAIL:=titles}"
  : "${QUIET_START:=21}"
  : "${QUIET_END:=7}"
  : "${DIGEST_HOURS:=7 17}"

  : "${GITHUB_AUTO_CREATE:=1}"
  : "${GITHUB_OWNER:=}"
  : "${EXPORT_DIR:=${DRIVE_EXPORT_DIR:-}}"
  EXPORT_DIR=$(expand_home "$EXPORT_DIR")
}

# ~ and ~/x -> $HOME and $HOME/x; anything else unchanged.
expand_home() { # path
  case $1 in
    '~') printf '%s' "$HOME" ;;
    '~/'*) printf '%s/%s' "$HOME" "${1#\~/}" ;;
    *) printf '%s' "$1" ;;
  esac
}

# The reverse, for paths written into project files: a path inside $HOME is
# written as ~/..., so the project also works where the home folder differs
# (another Mac with another user name).
home_path() { # path
  local h ph
  ph=$(cd -P "$HOME" 2>/dev/null && pwd) || ph=$HOME
  for h in "$HOME" "$ph"; do
    case $1 in
      "$h") printf '~'; return ;;
      "$h"/*) printf '~/%s' "${1#"$h"/}"; return ;;
    esac
  done
  printf '%s' "$1"
}

# project.env can be touched by the AIs in principle, so it is never
# sourced: values are read one at a time and validated.
kv_get() { # file key default
  local v
  v=$(grep -E "^$2=" "$1" 2>/dev/null | tail -n 1 | cut -d= -f2- |
      sed -E 's/[[:space:]]+#.*$//; s/^"//; s/"$//' || true)
  if [ -n "$v" ]; then printf '%s' "$v"; else printf '%s' "$3"; fi
}

# Set KEY=value in a KEY=value file: replace the last such line, or append.
kv_set() { # file key value [quote]
  local file=$1 key=$2 val=$3 q=${4:-}
  [ -f "$file" ] || : >"$file"
  if grep -qE "^$key=" "$file"; then
    K="$key" V="$q$val$q" perl -pi -e 's/^\Q$ENV{K}\E=.*$/$ENV{K}=$ENV{V}/' "$file"
  else
    printf '%s=%s%s%s\n' "$key" "$q" "$val" "$q" >>"$file"
  fi
}

int_setting() { # key default
  local v
  v=$(kv_get "$P/project.env" "$1" "$2")
  case $v in ''|*[!0-9]*) v=$2 ;; esac
  printf '%s' "$v"
}

# ---------------------------------------------------------------- output ---

log() {
  local line
  line="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
  if [ -n "${P:-}" ] && [ -d "$P/.loop" ]; then
    printf '%s\n' "$line" >>"$P/.loop/loop.log"
  fi
  printf '%s\n' "$line" >&2
}

die() { printf 'loop: %s\n' "$*" >&2; exit 1; }

has_text() { [ -f "$1" ] && grep -q '[^[:space:]]' "$1"; }

lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

slugify() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//'
}

is_macos() { [ "$(uname -s)" = Darwin ]; }

today() { date +%F; }

clock_at() { # epoch -> HH:MM (local time; works with BSD and GNU date)
  perl -e '@t = localtime(shift); printf "%02d:%02d", $t[2], $t[1]' "$1"
}

# Run a command with a time limit. macOS has no `timeout`, so perl's alarm
# is used: SIGALRM survives exec and ends the command when time is up.
with_timeout() {
  local secs=$1
  shift
  perl -e 'alarm shift @ARGV; exec @ARGV or die "exec failed: $!\n"' "$secs" "$@"
}

strip_ansi() {
  perl -pe 's/\e\[[0-9;?]*[ -\/]*[@-~]//g; s/\e\][^\a\e]*(?:\a|\e\\)//g; s/\e[()][0-9A-Za-z]//g; s/\r//g; s/[\x00-\x08\x0b\x0c\x0e-\x1f]//g'
}

xml_escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

# Projects made outside PROJECTS_DIR (newloop --in) are listed here, one
# path per line, so their names work in every command.
projects_list_file() { printf '%s/config/projects.list' "$KIT_HOME"; }

# Every project folder: those in PROJECTS_DIR, then the listed ones that exist.
project_dirs() {
  local f d
  for f in "$PROJECTS_DIR"/*/project.env; do
    if [ -f "$f" ]; then dirname "$f"; fi
  done
  [ -f "$(projects_list_file)" ] || return 0
  while IFS= read -r d; do
    if [ -n "$d" ] && [ -f "$d/project.env" ] && [ "$(dirname "$d")" != "$PROJECTS_DIR" ]; then printf '%s\n' "$d"; fi
  done <"$(projects_list_file)"
}

project_by_name() { # name ; prints its folder, or nothing
  # Reads to the end: stopping early would fail the pipe (pipefail).
  project_dirs | NAME=$1 perl -ne 'chomp; if (!$n && m{/\Q$ENV{NAME}\E$}) { print "$_\n"; $n = 1 }'
}

in_cloud_folder() { # path
  case $1 in
    *"Mobile Documents"*|*CloudStorage*|*"Google Drive"*|*Dropbox*|*OneDrive*) return 0 ;;
  esac
  return 1
}

# Is the git data of the repo at this path itself in a synced folder? (Work
# files there are fine when .git points elsewhere: --separate-git-dir.)
git_data_in_cloud() { # path
  in_cloud_folder "$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null || true)"
}

# --------------------------------------------------------- notifications ---

repo_web_url() {
  local u
  u=$(git -C "$P" remote get-url origin 2>/dev/null) || return 1
  u=$(printf '%s' "$u" | sed -E 's#^https://[^@/]*@github\.com/#https://github.com/#')
  case $u in
    git@github.com:*) u="https://github.com/${u#git@github.com:}" ;;
    https://github.com/*) ;;
    *) return 1 ;;
  esac
  printf '%s' "${u%.git}"
}

# Phone notifications are optional (NOTIFY=ntfy). With NOTIFY=none, Rex's
# status display (see lib/rex.sh) is how the loop tells you it needs you.
notify() { # title priority tags message [click-url]
  if [ "$NOTIFY" != ntfy ] || [ -z "$NTFY_TOPIC" ]; then
    return 0
  fi
  local args
  args=(-fsS -m 20 -H "Title: $1" -H "Priority: $2" -H "Tags: $3")
  if [ -n "${5:-}" ]; then args+=(-H "Click: $5"); fi
  if curl "${args[@]}" --data-binary "$4" "$NTFY_SERVER/$NTFY_TOPIC" >/dev/null 2>&1; then
    log "Notified: $1"
  else
    log "Notification failed: $1"
  fi
}

in_quiet_hours() {
  local h s e
  h=$((10#$(date +%H)))
  s=$((10#$QUIET_START))
  e=$((10#$QUIET_END))
  if [ "$s" -eq "$e" ]; then return 1; fi
  if [ "$s" -lt "$e" ]; then
    [ "$h" -ge "$s" ] && [ "$h" -lt "$e" ]
  else
    [ "$h" -ge "$s" ] || [ "$h" -lt "$e" ]
  fi
}

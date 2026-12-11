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
  # kit.env is yours (it is never edited by the AIs), so it is sourced.
  # shellcheck disable=SC1090
  . "$KIT_CONFIG"

  : "${PROJECTS_DIR:=$HOME/ai-projects}"
  : "${CLAUDE_BIN:=claude}"
  : "${AUTHOR_MODEL:=}"
  : "${AUTHOR_LABEL:=Claude Code}"
  : "${AUTHOR_MAX_TURNS:=60}"
  : "${AUTHOR_TIMEOUT_SEC:=2400}"
  : "${CLAUDE_ALLOWED_TOOLS:=Read,Write,Edit,Glob,Grep,WebSearch,WebFetch}"
  : "${AGY_BIN:=agy}"
  : "${REVIEW_MODEL:=Gemini 4 Neon}"
  : "${REVIEW_MODEL_ARGS:=}"
  : "${REVIEW_TIMEOUT_SEC:=1200}"
  : "${REVIEW_CMD:=}"
  : "${NTFY_SERVER:=https://ntfy.sh}"
  : "${NTFY_TOPIC:=}"
  : "${NTFY_DETAIL:=titles}"
  : "${QUIET_START:=21}"
  : "${QUIET_END:=7}"
  : "${DIGEST_HOURS:=7 17}"
  : "${GITHUB_AUTO_CREATE:=1}"
  : "${GITHUB_OWNER:=}"
  : "${DRIVE_EXPORT_DIR:=}"
}

# project.env can be touched by the AIs in principle, so it is never
# sourced: values are read one at a time and validated.
kv_get() { # file key default
  local v
  v=$(grep -E "^$2=" "$1" 2>/dev/null | tail -n 1 | cut -d= -f2- |
      sed -E 's/[[:space:]]+#.*$//; s/^"//; s/"$//' || true)
  if [ -n "$v" ]; then printf '%s' "$v"; else printf '%s' "$3"; fi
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

notify() { # title priority tags message [click-url]
  if [ -z "$NTFY_TOPIC" ]; then
    log "Notification skipped (NTFY_TOPIC is not set): $1"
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

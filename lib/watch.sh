# lib/watch.sh — what the loop is doing right now, for `loop watch`.
# Sourced by bin/loop after lib/code.sh. bash 3.2 compatible.
#
# Each step writes .loop/tmp/activity (git-ignored) when it starts and
# removes it when it ends. lib/watch.pl draws that, plus the item's rounds.

activity() { # orchestrator|A|B|checks what
  printf 'WHO=%s\nWHAT=%s\nSTART=%s\nPID=%s\n' "$1" "$2" "$(date +%s)" "$$" \
    >"$P/.loop/tmp/activity.new" && mv -f "$P/.loop/tmp/activity.new" "$P/.loop/tmp/activity"
}

activity_clear() { rm -f "$P/.loop/tmp/activity"; }

watch_running() {
  local pid
  pid=$(cat "$P/.loop/tmp/watch.pid" 2>/dev/null) || return 1
  [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

cmd_watch() {
  local proj="" mode=live a
  for a in "$@"; do
    case $a in
      --pane) mode=pane ;;
      --once) mode=once ;;
      --demo) mode=demo ;;
      -*) die "unknown option '$a' (use --pane, --once or --demo)" ;;
      *) proj=$a ;;
    esac
  done
  export CLAUDE_LABEL CODEX_LABEL AGY_LABEL
  if [ "$mode" = demo ]; then exec perl "$KIT_HOME/lib/watch.pl" demo; fi
  resolve_project "${proj:-.}"
  case $mode in
    once) exec perl "$KIT_HOME/lib/watch.pl" once "$P" ;;
    pane)
      if watch_running; then echo "The live view is already open."; return 0; fi
      if [ -z "${REX_BLOCK:-}" ] || ! rex_available; then
        echo "Not in a Rex pane. To see the live view, run this in another terminal: loop watch \"$P\""
        return 0
      fi
      "$REX_BIN" split -b "$REX_BLOCK" --split right --ratio 40 --focus=false --label loop-watch --cwd "$P" -- \
        "$KIT_HOME/bin/loop" watch "$P" >/dev/null || die "Rex couldn't open the pane. Run 'loop watch' in another terminal instead."
      echo "Opened the live view beside this pane."
      ;;
    live)
      echo $$ >"$P/.loop/tmp/watch.pid"
      exec perl "$KIT_HOME/lib/watch.pl" live "$P"
      ;;
  esac
}

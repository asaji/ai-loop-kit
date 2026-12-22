# lib/rex.sh — Rex (Superlogical) integration: status reporting and the
# project's Rex session. Sourced by bin/loop. bash 3.2 compatible.
#
# Status: Rex shows what a program reports with the Program Status
# escape sequence (OSC 7501) on its tab, in the session picker and in
# the iOS app's Activity view: working, blocked (waiting on you), done,
# error, idle. The loop writes it to its terminal when it runs inside Rex
# (REX_BLOCK is set). Anywhere else this is a no-op. REX_STATUS_OUT
# redirects it to a file (used by the tests).

rex_available() { command -v "$REX_BIN" >/dev/null 2>&1; }

rex_status() { # state [message] [kind]
  local out=${REX_STATUS_OUT:-} body m
  if [ -z "$out" ]; then
    [ -n "${REX_BLOCK:-}" ] || return 0
    out=/dev/tty
  fi
  body="state=$1"
  if [ -n "${3:-}" ]; then body="$body:kind=$3"; fi
  body="$body:app=ai-loop"
  if [ -n "${2:-}" ]; then
    m=$(printf '%s' "$2" | base64 | tr -d '\n')
    body="$body:msg=$m"
  fi
  { printf '\033]7501;%s\033\\' "$body" >>"$out"; } 2>/dev/null || true
}

rex_session_name() { printf 'loop-%s' "$(slugify "$PNAME")"; }

rex_session_exists() {
  "$REX_BIN" ls 2>/dev/null | grep -Fq -- "$(rex_session_name)"
}

# Open the project's Rex session:
#   ┌──────────────────────────┬──────────────────┐
#   │ orchestrator (you chat)  │ live view        │
#   │                          ├──────────────────┤
#   │                          │ worker A log     │
#   ├──────────────────────────┼──────────────────┤
#   │ heartbeat (loop run)     │ worker B log     │
#   └──────────────────────────┴──────────────────┘
# Code projects have no heartbeat, so no heartbeat pane.
rex_open_session() {
  local s orch_cmd
  s=$(rex_session_name)
  if rex_session_exists; then
    echo "Rex session '$s' is already open."
    return 0
  fi
  touch "$P/.loop/role-orchestrator.log" "$P/.loop/role-A.log" "$P/.loop/role-B.log"
  orch_cmd=$(agent_interactive_cmd "$ORCHESTRATOR")
  "$REX_BIN" new "$s" --cwd "$P" -- bash -lc "$orch_cmd; exec \"\${SHELL:-/bin/bash}\" -l" >/dev/null ||
    return 1
  is_code || "$REX_BIN" run -s "$s" --split below --ratio 25 --label heartbeat --cwd "$P" -- \
    bash -lc '"$0" run "$1"; echo; echo "Heartbeat stopped. Press Enter to close this pane."; read -r _' \
    "$KIT_HOME/bin/loop" "$P" >/dev/null || return 1
  "$REX_BIN" run -s "$s" --split right --ratio 40 --label loop-watch --cwd "$P" -- \
    "$KIT_HOME/bin/loop" watch "$P" >/dev/null || return 1
  "$REX_BIN" run -s "$s" -b loop-watch --split below --label worker-a --cwd "$P" -- \
    tail -n 80 -F "$P/.loop/role-A.log" >/dev/null || return 1
  "$REX_BIN" run -s "$s" -b worker-a --split below --label worker-b --cwd "$P" -- \
    tail -n 80 -F "$P/.loop/role-B.log" >/dev/null || return 1
  echo "Opened Rex session '$s': orchestrator, live view and both workers$(is_code || printf ', and the heartbeat')."
  echo "Pick it in the Rex app (Mac or iPhone). Talk to the loop in the orchestrator pane."
}

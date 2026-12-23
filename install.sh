#!/usr/bin/env bash
# install.sh — one-time setup of ai-loop-kit on the machine that runs the loop.
#   ./install.sh     check tools, write config/kit.env, put `loop` and
#                    `newloop` on PATH, install the Claude Code commands
# Safe to run again: it never overwrites config/kit.env.
# Easiest: open claude, codex or agy in this folder and say "start a loop";
# the agent runs this for you (playbooks/start.md).
set -euo pipefail

KIT_HOME=$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)

ok() { printf '  ok    %s\n' "$*"; }
warn() { printf '  WARN  %s\n' "$*"; }

echo "ai-loop-kit setup"
echo "Kit folder: $KIT_HOME"
case $(git -C "$KIT_HOME" rev-parse --absolute-git-dir 2>/dev/null || true) in
  *"Mobile Documents"*|*CloudStorage*|*"Google Drive"*|*Dropbox*|*OneDrive*)
    warn "this folder's git data is cloud-synced, which can corrupt it. Move it out (run in this folder):"
    echo "          mkdir -p ~/GitRepos && git init --separate-git-dir ~/GitRepos/ai-loop-kit.git" ;;
esac
echo

echo "1. Tools"
missing=0
for t in git perl curl tar; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t"; else warn "$t not found"; missing=1; fi
done
agents=0
found=""
for pair in "claude:Claude Code" "codex:Codex CLI" "agy:Antigravity CLI"; do
  t=${pair%%:*}
  name=${pair#*:}
  if command -v "$t" >/dev/null 2>&1; then
    ok "$t ($name) $("$t" --version </dev/null 2>/dev/null | head -n 1 || true)"
    agents=$((agents + 1))
    found="$found$t "
  else
    printf '  --    %s (%s) not installed\n' "$t" "$name"
  fi
done
if [ "$agents" -eq 0 ]; then
  warn "no agent CLI found. Install at least one (two different ones cross-check best) and sign in once interactively."
  missing=1
elif [ "$agents" -eq 1 ]; then
  warn "only one agent CLI found: both workers will be the same agent. A second one (claude, codex or agy) makes the cross-check stronger."
fi
if command -v rex >/dev/null 2>&1; then ok "rex (Rex)"
else printf '  --    rex not installed (needed for HEARTBEAT=rex; launchd or terminal work without it)\n'; fi
if command -v gh >/dev/null 2>&1; then
  if gh auth status >/dev/null 2>&1; then ok "gh (signed in)"; else warn "gh installed but not signed in: run 'gh auth login'"; fi
else
  printf '  --    gh not installed: projects stay local (brew install gh)\n'
fi
echo

echo "2. Settings"
cfg="$KIT_HOME/config/kit.env"
if [ -f "$cfg" ]; then
  ok "config/kit.env already exists (left unchanged)"
else
  cp "$KIT_HOME/config/kit.env.example" "$cfg"
  topic="ailoop-$(perl -e 'open my $f, "<", "/dev/urandom" or die; read $f, my $b, 20; my @c = ("a".."z", 0..9); print join "", map { $c[ord($_) % 36] } split //, $b')"
  NEWTOPIC="$topic" perl -pi -e 's/^NTFY_TOPIC=""/NTFY_TOPIC="$ENV{NEWTOPIC}"/' "$cfg"
  if ! command -v rex >/dev/null 2>&1; then
    if [ "$(uname -s)" = Darwin ]; then h=launchd; else h=terminal; fi
    H="$h" perl -pi -e 's/^HEARTBEAT="rex"/HEARTBEAT="$ENV{H}"/' "$cfg"
    ok "Rex not found, so HEARTBEAT=$h (change with: loop config HEARTBEAT=rex)"
  fi
  # Default team: agents that are actually here, two different ones if possible.
  # shellcheck disable=SC2086
  set -- $found
  if [ $# -gt 0 ] && [ "$found" != "claude codex agy " ]; then
    O=$1 W="$1,${2:-$1}" perl -pi -e 's/^DEFAULT_ORCHESTRATOR=.*/DEFAULT_ORCHESTRATOR="$ENV{O}"/; s/^DEFAULT_WORKERS=.*/DEFAULT_WORKERS="$ENV{W}"/' "$cfg"
    ok "default team: orchestrator $1, workers $1 and ${2:-$1}"
  fi
  ok "created config/kit.env (phone notifications off; topic ready if you turn them on)"
fi
# shellcheck disable=SC1090
. "$cfg"
PROJECTS_DIR=${PROJECTS_DIR:-$HOME/ai-projects}
mkdir -p "$PROJECTS_DIR"
ok "projects folder: $PROJECTS_DIR"
echo

echo "3. Commands"
mkdir -p "$HOME/.local/bin"
ln -sf "$KIT_HOME/bin/loop" "$HOME/.local/bin/loop"
ln -sf "$KIT_HOME/bin/newloop" "$HOME/.local/bin/newloop"
chmod +x "$KIT_HOME/bin/loop" "$KIT_HOME/bin/newloop"
ok "loop and newloop linked into ~/.local/bin"
# shellcheck disable=SC2088,SC2016
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) warn "~/.local/bin isn't on your PATH. Add this line to ~/.zshrc (or ~/.bashrc), then open a new terminal:"
     echo '          export PATH="$HOME/.local/bin:$PATH"' ;;
esac
if command -v claude >/dev/null 2>&1 || [ -d "$HOME/.claude" ]; then
  mkdir -p "$HOME/.claude/commands"
  for f in "$KIT_HOME"/claude-commands/*.md; do
    KH="$KIT_HOME" perl -pe 's/\{\{KIT_HOME\}\}/$ENV{KH}/g' "$f" >"$HOME/.claude/commands/$(basename "$f")"
  done
  ok "Claude Code commands installed: /loop-setup, /intake, /crosscheck"
fi
echo

echo "4. Antigravity model"
if command -v agy >/dev/null 2>&1; then
  if [ -z "${AGY_MODEL_ARGS:-}" ]; then
    printf '  --    agy uses its default model. To pin one: loop config AGY_MODEL_ARGS="--model <slug>" (agy models lists them)\n'
  else
    ok "agy model flags: $AGY_MODEL_ARGS"
  fi
  case ${AGY_EXTRA_ARGS:-} in
    *print-timeout*)
      if ! agy --help </dev/null 2>&1 | grep 'print-timeout' >/dev/null; then
        warn "this agy doesn't list --print-timeout; clear it with: loop config AGY_EXTRA_ARGS="
      fi ;;
  esac
else
  printf '  --    agy not installed (skipped)\n'
fi
echo

echo "Next:"
echo "  - Open claude, codex or agy in $KIT_HOME and say \"start a loop\"."
echo "    The agent asks which agents to use and who orchestrates, creates the project and runs the intake."
echo "  - Or by hand: newloop <name> [--from <folder>], then loop open <name>"
echo "  - Check everything any time: loop doctor"
[ "$missing" = 0 ] || echo "  - Fix the WARN lines about missing tools first."

#!/usr/bin/env bash
# install.sh — one-time setup of ai-loop-kit on the Mac that runs the loop.
#   ./install.sh            check tools, write config, install commands
#   ./install.sh --github   also make this kit folder a git repo and push it
#                           to a private GitHub repo named ai-loop-kit
# Safe to run again: it never overwrites config/kit.env.
set -euo pipefail

KIT_HOME=$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)
want_github=0
[ "${1:-}" = "--github" ] && want_github=1

ok() { printf '  ok    %s\n' "$*"; }
warn() { printf '  WARN  %s\n' "$*"; }

echo "ai-loop-kit setup"
echo "Kit folder: $KIT_HOME"
echo

echo "1. Tools"
missing=0
for t in git perl curl tar; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t"; else warn "$t not found"; missing=1; fi
done
if command -v claude >/dev/null 2>&1; then ok "claude ($(claude --version 2>/dev/null | head -n 1))"
else warn "Claude Code (claude) not found: install it and sign in once"; missing=1; fi
if command -v agy >/dev/null 2>&1; then ok "agy ($(agy --version 2>/dev/null | head -n 1))"
else warn "Antigravity CLI (agy) not found: install it and run 'agy' once to sign in"; missing=1; fi
if command -v gh >/dev/null 2>&1; then
  if gh auth status >/dev/null 2>&1; then ok "gh (signed in)"; else warn "gh installed but not signed in: run 'gh auth login'"; fi
else
  warn "GitHub CLI (gh) not found: projects will stay local until you install it (brew install gh)"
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
  drive=""
  for d in "$HOME"/Library/CloudStorage/GoogleDrive-*/"My Drive"/"AI Projects"; do
    [ -d "$d" ] && drive=$d && break
  done
  if [ -n "$drive" ]; then
    DRIVE="$drive" perl -pi -e 's/^DRIVE_EXPORT_DIR=""/DRIVE_EXPORT_DIR="$ENV{DRIVE}"/' "$cfg"
    ok "Drive export folder: $drive"
  else
    warn "Google Drive 'AI Projects' folder not found; set DRIVE_EXPORT_DIR in config/kit.env if you want sign-off copies there"
  fi
  ok "created config/kit.env with notification topic: $topic"
fi
# shellcheck disable=SC1090
. "$cfg"
mkdir -p "$PROJECTS_DIR"
ok "projects folder: $PROJECTS_DIR"
echo

echo "3. Commands"
mkdir -p "$HOME/.local/bin"
ln -sf "$KIT_HOME/bin/loop" "$HOME/.local/bin/loop"
ln -sf "$KIT_HOME/bin/newloop" "$HOME/.local/bin/newloop"
chmod +x "$KIT_HOME/bin/loop" "$KIT_HOME/bin/newloop"
ok "loop and newloop linked into ~/.local/bin"
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) warn "~/.local/bin isn't on your PATH. Add this line to ~/.zshrc, then open a new terminal:"
     echo '          export PATH="$HOME/.local/bin:$PATH"' ;;
esac
mkdir -p "$HOME/.claude/commands"
for f in "$KIT_HOME"/claude-commands/*.md; do
  KH="$KIT_HOME" perl -pe 's/\{\{KIT_HOME\}\}/$ENV{KH}/g' "$f" >"$HOME/.claude/commands/$(basename "$f")"
done
ok "Claude Code commands installed: /intake, /crosscheck"
echo

echo "4. Reviewer model"
if command -v agy >/dev/null 2>&1; then
  lines=$(agy --help 2>/dev/null | grep -i 'model' || true)
  if [ -n "$lines" ]; then
    echo "  agy's model options:"
    printf '%s\n' "$lines" | sed 's/^/          /'
  fi
fi
if [ -z "${REVIEW_MODEL_ARGS:-}" ]; then
  warn "REVIEW_MODEL_ARGS is empty, so reviews use agy's default model. To pin Neon, set it in config/kit.env (see README, 'Pin the reviewer to Neon')."
else
  ok "reviewer flags: $REVIEW_MODEL_ARGS"
fi
echo

if [ "$want_github" = 1 ]; then
  echo "5. GitHub repo for the kit"
  case $KIT_HOME in
    *"Mobile Documents"*|*CloudStorage*)
      warn "this kit folder is in iCloud/Drive. Git inside a synced folder can be corrupted by sync."
      warn "Recommended: copy the kit to a local folder first, e.g. ~/ai-projects/ai-loop-kit, and run install.sh there." ;;
  esac
  cd "$KIT_HOME"
  if [ ! -d .git ]; then
    git init -q -b main 2>/dev/null || { git init -q && git checkout -q -b main; }
    git add -A
    git commit -q -m "ai-loop-kit initial version"
    ok "git repo created"
  else
    ok "already a git repo"
  fi
  if git remote get-url origin >/dev/null 2>&1; then
    ok "remote already set: $(git remote get-url origin)"
  elif command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    if gh repo view ai-loop-kit >/dev/null 2>&1; then
      warn "a GitHub repo named ai-loop-kit already exists. Clone it instead of pushing this copy:"
      echo "          git clone $(gh repo view ai-loop-kit --json url -q .url) ~/ai-projects/ai-loop-kit"
    else
      gh repo create ai-loop-kit --private --source . --push && ok "pushed to private repo ai-loop-kit"
    fi
  else
    warn "gh not signed in; skipped creating the GitHub repo"
  fi
  echo
fi

echo "Next:"
echo "  - In the ntfy app on your iPhone, subscribe to topic: ${NTFY_TOPIC:-<set NTFY_TOPIC in config/kit.env>}"
echo "    then run: loop notify-test"
echo "  - Start a project:"
echo "      newloop <name> --from \"<existing folder>\"    (existing work)"
echo "      newloop <name>                                (new idea)"
echo "    then: cd ~/ai-projects/<name> && claude, and type /intake"
[ "$missing" = 0 ] || echo "  - Fix the WARN lines about missing tools first."

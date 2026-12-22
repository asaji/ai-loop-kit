# lib/agents.sh — how the loop calls each agent CLI without a person
# watching. Sourced by bin/loop after lib/common.sh. bash 3.2 compatible.
#
# Supported agents (the names used in project.env):
#   claude  Claude Code        `claude -p`, prompt on stdin
#   codex   OpenAI Codex CLI   `codex exec`, sandboxed
#   agy     Antigravity CLI    `agy -p` (Gemini), or any AGY_CMD
#
# Two modes:
#   read   the agent answers in text and must not change files (audits).
#   write  the agent's job is to change project files (plan, draft,
#          revise, close, summary). Claude and Codex edit the files
#          themselves. Antigravity's headless mode can't be trusted to
#          edit files unattended, so it answers with whole files between
#          markers and the loop writes them (only the files that step is
#          allowed to change; see apply_file_blocks).

# shellcheck disable=SC2034  # used by bin/loop
AGENTS_KNOWN="claude codex agy"

agent_valid() {
  case ${1:-} in claude|codex|agy) return 0 ;; esac
  return 1
}

agent_label() {
  case $1 in
    claude) printf '%s' "$CLAUDE_LABEL" ;;
    codex) printf '%s' "$CODEX_LABEL" ;;
    agy) printf '%s' "$AGY_LABEL" ;;
    *) printf '%s' "$1" ;;
  esac
}

agent_bin() {
  case $1 in
    claude) printf '%s' "$CLAUDE_BIN" ;;
    codex) printf '%s' "$CODEX_BIN" ;;
    agy) printf '%s' "$AGY_BIN" ;;
  esac
}

agent_installed() {
  local b
  b=$(agent_bin "$1")
  [ -n "$b" ] || return 1
  command -v "$b" >/dev/null 2>&1
}

# Agents that edit files themselves in write mode.
agent_writes_files() {
  case $1 in claude|codex) return 0 ;; esac
  return 1
}

# The command that opens an agent interactively as the project's
# orchestrator (used for the Rex orchestrator pane), shell-quoted.
agent_interactive_cmd() { # agent
  local opening="You are the orchestrator of this ai-loop-kit project. Read AGENTS.md and follow its section 0: give me a short status, then ask what I'd like to do."
  case $1 in
    claude) printf '%q %q' "$CLAUDE_BIN" "$opening" ;;
    codex) printf '%q %q' "$CODEX_BIN" "$opening" ;;
    agy) printf '%q -i %q' "$AGY_BIN" "$opening" ;;
  esac
}

# ------------------------------------------------------------ execution ---

# agent_exec agent mode prompt-file out-file seconds
# Runs the agent in the project folder $P. The agent's answer (its final
# message) ends up in out-file; diagnostics in out-file.err.
agent_exec() {
  local agent=$1 mode=$2 pf=$3 out=$4 secs=$5 rc=0
  : >"$out"
  : >"$out.err"
  code_guard_save
  case $agent in
    claude) _exec_claude "$mode" "$pf" "$out" "$secs" || rc=1 ;;
    codex) _exec_codex "$mode" "$pf" "$out" "$secs" || rc=1 ;;
    agy) _exec_agy "$pf" "$out" "$secs" || rc=1 ;;
    *) log "Unknown agent '$agent'"; return 1 ;;
  esac
  code_guard_restore
  return "$rc"
}

# Claude Code: prompt on stdin. Write mode auto-accepts edits inside the
# project; read mode gets read-only tools. No shell in either mode
# (Bash is explicitly denied, which also overrides any allow rule in the
# project's .claude/settings.json, which is meant for the orchestrator).
_exec_claude() {
  local mode=$1 pf=$2 out=$3 secs=$4 args
  if [ "$mode" = write ]; then
    args=(-p "Follow the instructions provided on stdin. Work only inside the current folder."
          --permission-mode acceptEdits
          --allowedTools "$CLAUDE_ALLOWED_TOOLS"
          --disallowedTools "Bash")
  else
    args=(-p "Follow the instructions provided on stdin. Reply with text only; do not change any files."
          --allowedTools "$CLAUDE_READ_TOOLS"
          --disallowedTools "Bash,Write,Edit,NotebookEdit")
  fi
  args+=(--max-turns "$CLAUDE_MAX_TURNS" --output-format text)
  if [ -n "$CLAUDE_MODEL" ]; then args+=(--model "$CLAUDE_MODEL"); fi
  (cd "$P" && with_timeout "$secs" "$CLAUDE_BIN" "${args[@]}" <"$pf" >"$out" 2>"$out.err")
}

# Codex: `codex exec` with its OS sandbox. Write mode may change files in
# the project folder only (workspace-write: no network for commands; the
# built-in web search still works); read mode is read-only. The final
# message is written to out-file with -o.
_exec_codex() {
  local mode=$1 pf=$2 out=$3 secs=$4 args extra sandbox=read-only rc=0
  if [ "$mode" = write ]; then sandbox=workspace-write; fi
  args=(exec --sandbox "$sandbox" --skip-git-repo-check --ephemeral -C "$P" -o "$out")
  if [ -n "$CODEX_MODEL" ]; then args+=(-m "$CODEX_MODEL"); fi
  extra=()
  if [ -n "$CODEX_EXTRA_ARGS" ]; then read -r -a extra <<<"$CODEX_EXTRA_ARGS"; fi
  (cd "$P" && with_timeout "$secs" "$CODEX_BIN" "${args[@]}" ${extra[@]+"${extra[@]}"} "$(cat "$pf")" \
     </dev/null >"$out.stdout" 2>"$out.err") || rc=1
  # Older versions may not write -o when the run fails; fall back to stdout.
  if ! has_text "$out" && has_text "$out.stdout"; then cp "$out.stdout" "$out"; fi
  return "$rc"
}

# Antigravity CLI: prompt as an argument to -p. Known issue: print mode
# can emit nothing when stdout isn't a terminal, so an empty answer is
# retried once inside a pseudo-terminal. AGY_CMD replaces agy entirely
# with any command that reads the prompt on stdin and prints the answer.
_exec_agy() {
  local pf=$1 out=$2 secs=$3 prompt margs eargs
  if [ -n "$AGY_CMD" ]; then
    (cd "$P" && with_timeout "$secs" bash -c "$AGY_CMD" <"$pf" >"$out" 2>"$out.err") || true
    has_text "$out"
    return
  fi
  prompt=$(cat "$pf")
  margs=()
  eargs=()
  if [ -n "$AGY_MODEL_ARGS" ]; then read -r -a margs <<<"$AGY_MODEL_ARGS"; fi
  if [ -n "$AGY_EXTRA_ARGS" ]; then read -r -a eargs <<<"$AGY_EXTRA_ARGS"; fi
  (cd "$P" && with_timeout "$secs" "$AGY_BIN" -p "$prompt" ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"} \
     >"$out" 2>"$out.err" </dev/null) || true
  if ! has_text "$out"; then
    log "Antigravity printed nothing; retrying inside a pseudo-terminal."
    if is_macos; then
      (cd "$P" && with_timeout "$secs" script -q /dev/null "$AGY_BIN" -p "$prompt" \
         ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"} >"$out.tty" 2>>"$out.err" </dev/null) || true
    else
      (cd "$P" && with_timeout "$secs" script -qec \
         "$(printf '%q ' "$AGY_BIN" -p "$prompt" ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"})" /dev/null \
         >"$out.tty" 2>>"$out.err" </dev/null) || true
    fi
    strip_ansi <"$out.tty" >"$out" 2>/dev/null || true
  fi
  has_text "$out"
}

# ---------------------------------------------------- file-block answers ---

# Apply an answer written in the file-block format to the project:
#   <<<FILE: path>>> ... <<<END FILE>>>      replace the whole file
#   <<<APPEND: path>>> ... <<<END APPEND>>>  add to the file (CHANGELOG.md:
#                                            inserted above the newest entry)
# Only paths listed in the remaining arguments are written. A replacement
# that would shrink AGENDA, DECISIONS, ASSUMPTIONS, SUMMARY or CHANGELOG to
# under half its size is refused as a likely truncation.
apply_file_blocks() { # answer-file allowed-path...
  local answer=$1
  shift
  ALLOWED="$(printf '%s\n' "$@")" PROJECT="$P" perl -e '
    use strict; use warnings;
    my %ok = map { $_ => 1 } grep { length } split /\n/, $ENV{ALLOWED};
    my $root = $ENV{PROJECT};
    local $/; my $text = <STDIN>; $text =~ s/\r//g;
    my $n = 0;
    while ($text =~ /^<<<(FILE|APPEND):\s*(.+?)\s*>>>[ \t]*\n(.*?)^<<<END (?:FILE|APPEND)>>>[ \t]*$/msg) {
      my ($kind, $path, $body) = ($1, $2, $3);
      $path =~ s/^\.\///; $path =~ s/^`|`$//g;
      if (!$ok{$path} || $path =~ /\.\./) { print STDERR "skipped $path (not allowed in this step)\n"; next; }
      if ($body =~ /\A```[^\n]*\n(.*)\n```\s*\z/s) { $body = "$1\n"; }
      my $f = "$root/$path";
      my $old = -f $f ? do { open my $h, "<", $f or die; local $/; <$h> } : "";
      my $new;
      if ($kind eq "FILE") {
        if ($path =~ /^(AGENDA|DECISIONS|ASSUMPTIONS|SUMMARY|CHANGELOG)\.md$/
            && length($old) > 400 && length($body) < length($old) / 2) {
          print STDERR "refused $path: the new version is less than half the size of the old one\n"; next;
        }
        $new = $body;
      } elsif ($path eq "CHANGELOG.md" && $old =~ /^## /m) {
        ($new = $old) =~ s/^(## )/$body\n$1/m;
      } else {
        $new = $old . ($old eq "" || $old =~ /\n\z/ ? "" : "\n") . $body;
      }
      (my $dir = $f) =~ s{/[^/]+$}{};
      system("mkdir", "-p", $dir) == 0 or die "mkdir $dir failed\n";
      open my $o, ">", $f or die "cannot write $f\n"; print $o $new; close $o;
      print STDERR "wrote $path\n"; $n++;
    }
    print STDERR "no file blocks found\n" if !$n;
  ' <"$answer"
}

# Embed project files in a prompt, for agents that get their material in
# the prompt instead of reading the folder.
embed() { # relative-path [max-bytes]
  local f=$1 max=${2:-150000}
  [ -f "$P/$f" ] || return 0
  printf '\n===== FILE: %s =====\n' "$f"
  head -c "$max" "$P/$f"
  printf '\n===== END FILE: %s =====\n' "$f"
}

embed_sources() { # [total-byte-budget]
  local budget=${1:-250000} total=0 rel size
  printf '\n# Source files (text files excerpted, others listed by name)\n'
  (cd "$P" && find sources -type f ! -name '.gitkeep' ! -name '.DS_Store' 2>/dev/null | LC_ALL=C sort) |
  while IFS= read -r rel; do
    case $(lc "$rel") in
      *.md|*.txt|*.csv|*.tsv|*.json)
        size=$(wc -c <"$P/$rel" | tr -d ' ')
        if [ "$total" -lt "$budget" ]; then
          embed "$rel" 40000
          total=$((total + (size < 40000 ? size : 40000)))
        else
          printf -- '- %s (not excerpted: size limit reached)\n' "$rel"
        fi
        ;;
      *) printf -- '- %s (binary or office file; not excerpted)\n' "$rel" ;;
    esac
  done
}

embed_reports() { # [total-byte-budget]
  local budget=${1:-250000} total=0 rel size
  (cd "$P" && find reports -type f -name '*.md' 2>/dev/null | LC_ALL=C sort) |
  while IFS= read -r rel; do
    size=$(wc -c <"$P/$rel" | tr -d ' ')
    if [ "$total" -lt "$budget" ]; then
      embed "$rel" 60000
      total=$((total + (size < 60000 ? size : 60000)))
    else
      printf -- '- %s (not included: size limit reached)\n' "$rel"
    fi
  done
}

list_reports() {
  printf '\nReports so far:\n'
  (cd "$P" && find reports -type f -name '*.md' 2>/dev/null | LC_ALL=C sort | sed 's/^/- /')
}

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
#          themselves, and so does Antigravity when it builds code (see
#          agy_settings). In research projects Antigravity answers with
#          whole files between markers and the loop writes them (only the
#          files that step is allowed to change; see apply_file_blocks).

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

# Agents that can build in code projects. A custom AGY_CMD only prints
# text, so it can't.
agent_builds_code() {
  case $1 in
    claude|codex) return 0 ;;
    agy) [ -z "$AGY_CMD" ] ;;
    *) return 1 ;;
  esac
}

# Agents that edit files themselves in write mode, in this project.
agent_writes_files() {
  case $1 in
    claude|codex) return 0 ;;
    agy) is_code && agent_builds_code agy ;;
    *) return 1 ;;
  esac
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
# message) ends up in out-file, what the CLI printed in out-file.raw,
# diagnostics in out-file.err, and the outcome in out-file.meta (error kind,
# tokens; see lib/answer.pl). With AGENT_SCHEMA set to a JSON schema file,
# the answer is also in out-file.data.
# When Antigravity is at its usage limit, the step runs once more on
# AGY_FALLBACK_MODEL, and AGENT_STAND_IN is set to that model's label.
agent_exec() {
  local agent=$1 mode=$2 pf=$3 out=$4 secs=$5 msg
  AGENT_STAND_IN=""
  if _agent_exec "$@"; then return 0; fi
  [ "$agent" = agy ] && [ "$(agent_meta "$out" KIND)" = limit ] && agy_can_fall_back || return 1
  log "$AGY_LABEL is at its usage limit; running this step on $AGY_FALLBACK_MODEL instead."
  cp "$out.meta" "$out.limit"
  cp "$out.err" "$out.limit.err"
  {
    cat "$pf"
    printf '\n# Stand-in run\nYou are %s, standing in for %s, which reached its usage limit. Where these instructions give that name as yours (for example as the author of a file), write your own name instead. That run may have stopped partway: if files for this step already hold partial work, check it and finish it.\n' \
      "$(agy_fallback_label)" "$AGY_LABEL"
  } >"$pf.fallback"
  if AGY_MODEL_ARGS="--model $AGY_FALLBACK_MODEL" _agent_exec agy "$mode" "$pf.fallback" "$out" "$secs"; then
    AGENT_STAND_IN=$(agy_fallback_label)
    return 0
  fi
  # Whatever stopped the stand-in, the cause is still the limit: keep that
  # as the outcome, so the loop waits instead of counting a failure.
  msg=$(agent_meta "$out" MSG)
  cat "$out.limit.err" >>"$out.err"
  sed '/^MSG=/d' "$out.limit" >"$out.meta"
  printf 'MSG=%s; the fallback %s failed too: %s\n' "$(sed -n 's/^MSG=//p' "$out.limit")" \
    "$AGY_FALLBACK_MODEL" "${msg:-no answer}" >>"$out.meta"
  return 1
}

agy_fallback_label() { printf '%s (Antigravity CLI)' "$AGY_FALLBACK_MODEL"; }

# Antigravity has one usage pool for Gemini and one for all other models.
agy_pool() { # model name or flags
  case $(lc "$1") in *claude*|*gpt*) echo other ;; *) echo gemini ;; esac
}

# A fallback only helps when it draws on the other pool.
agy_can_fall_back() {
  [ -n "$AGY_FALLBACK_MODEL" ] && [ -z "$AGY_CMD" ] &&
    [ "$(agy_pool "$AGY_FALLBACK_MODEL")" != "$(agy_pool "$AGY_MODEL_ARGS")" ]
}

_agent_exec() {
  local agent=$1 mode=$2 pf=$3 out=$4 secs=$5 rc=0
  : >"$out"
  : >"$out.err"
  : >"$out.raw"
  rm -f "$out.data" "$out.meta"
  code_guard_save
  case $agent in
    claude) _exec_claude "$mode" "$pf" "$out" "$secs" || rc=$? ;;
    codex) _exec_codex "$mode" "$pf" "$out" "$secs" || rc=$? ;;
    agy) _exec_agy "$mode" "$pf" "$out" "$secs" || rc=$? ;;
    *) log "Unknown agent '$agent'"; return 1 ;;
  esac
  code_guard_restore
  perl "$KIT_HOME/lib/answer.pl" "$agent" "$out.raw" "$out" "$rc" || rc=1
  if [ "$rc" -eq 0 ] && { [ "$mode" = read ] || [ "$agent" = agy ]; }; then has_text "$out" || rc=1; fi
  [ "$rc" -eq 0 ]
}

agent_meta() { # out-file KEY
  sed -n "s/^$2=//p" "$1.meta" 2>/dev/null | head -n 1 || true
}

# Claude Code: prompt on stdin. Write mode auto-accepts edits inside the
# project; read mode gets read-only tools. No shell in either mode
# (Bash is explicitly denied, which also overrides any allow rule in the
# project's .claude/settings.json, which is meant for the orchestrator).
# --tools and --strict-mcp-config leave out every other tool and all of the
# user's connectors (mail, drive, ...): an unattended step needs neither,
# and loading them costs tokens on every run.
_exec_claude() {
  local mode=$1 pf=$2 out=$3 secs=$4 args tools
  if [ "$mode" = write ]; then
    args=(-p "Follow the instructions provided on stdin. Work only inside the current folder."
          --permission-mode acceptEdits
          --allowedTools "$CLAUDE_ALLOWED_TOOLS"
          --disallowedTools "Bash")
    tools=$CLAUDE_ALLOWED_TOOLS
  else
    args=(-p "Follow the instructions provided on stdin. Reply with text only; do not change any files."
          --allowedTools "$CLAUDE_READ_TOOLS"
          --disallowedTools "Bash,Write,Edit,NotebookEdit")
    tools=$CLAUDE_READ_TOOLS
  fi
  # --tools takes bare names: Read(docs/**) -> Read
  args+=(--tools "$(printf '%s' "$tools" | sed 's/([^)]*)//g')" --strict-mcp-config)
  args+=(--max-turns "$CLAUDE_MAX_TURNS" --output-format json)
  if [ -n "${AGENT_SCHEMA:-}" ]; then args+=(--json-schema "$(cat "$AGENT_SCHEMA")"); fi
  if [ -n "$CLAUDE_MODEL" ]; then args+=(--model "$CLAUDE_MODEL"); fi
  (cd "$P" && with_timeout "$secs" "$CLAUDE_BIN" "${args[@]}" <"$pf" >"$out.raw" 2>"$out.err")
}

# Codex: `codex exec` with its OS sandbox. Write mode may change files in
# the project folder only (workspace-write: no network for commands; the
# built-in web search still works); read mode is read-only. The final
# message is written to out-file with -o.
_exec_codex() {
  local mode=$1 pf=$2 out=$3 secs=$4 args extra sandbox=read-only
  if [ "$mode" = write ]; then sandbox=workspace-write; fi
  # No apps or plugins: those are the user's connected accounts.
  args=(exec --sandbox "$sandbox" --disable apps --disable plugins --skip-git-repo-check --ephemeral --json -C "$P" -o "$out")
  if [ -n "${AGENT_SCHEMA:-}" ]; then args+=(--output-schema "$AGENT_SCHEMA"); fi
  if [ -n "$CODEX_MODEL" ]; then args+=(-m "$CODEX_MODEL"); fi
  extra=()
  if [ -n "$CODEX_EXTRA_ARGS" ]; then read -r -a extra <<<"$CODEX_EXTRA_ARGS"; fi
  (cd "$P" && with_timeout "$secs" "$CODEX_BIN" "${args[@]}" ${extra[@]+"${extra[@]}"} "$(cat "$pf")" \
     </dev/null >"$out.raw" 2>"$out.err")
}

agy_has_settings() {
  with_timeout 10 "$AGY_BIN" --help </dev/null 2>&1 | grep -E '^ *--settings' >/dev/null
}

# Permission rules for one Antigravity run, as JSON. No shell and no
# connectors (MCP) in either mode. read: no file changes. write: edits
# inside the project folder only, and not the files that decide what the
# loop runs or which repo it commits to.
agy_settings() { # read|write
  MODE=$1 PROJECT=$P perl -e '
    my $p = $ENV{PROJECT};
    $p =~ s/(["\\])/\\$1/g;
    my (@allow, @deny) = ();
    if ($ENV{MODE} eq "write") {
      @allow = ("write_file($p)", "read_file($p)");
      @deny = ("command(*)", "mcp(*)", map { "write_file($p/$_)" } qw(project.env .git worktree/.git));
    } else {
      @deny = ("write_file(*)", "command(*)", "mcp(*)");
    }
    my $list = sub { join ",", map { "\"$_\"" } @_ };
    printf "{\"permissions\":{\"allow\":[%s],\"deny\":[%s]}}", $list->(@allow), $list->(@deny);
  '
}

# Antigravity CLI: prompt as an argument to -p. Known issue: print mode
# can emit nothing when stdout isn't a terminal, so an empty answer is
# retried once inside a pseudo-terminal. AGY_CMD replaces agy entirely
# with any command that reads the prompt on stdin and prints the answer
# (the permission rules below don't apply to it).
#
# Without rules, print mode runs shell commands and writes anywhere without
# asking, so every run gets its own (--settings: this run only, the user's
# settings file is not changed). Deny rules win over the user's own allow
# rules. An agy without --settings is refused.
_exec_agy() {
  local mode=$1 pf=$2 out=$3 secs=$4 prompt margs eargs extra rc=0
  if [ -n "$AGY_CMD" ]; then
    (cd "$P" && with_timeout "$secs" bash -c "$AGY_CMD" <"$pf" >"$out.raw" 2>"$out.err")
    return
  fi
  if ! agy_has_settings; then
    log "This Antigravity CLI has no --settings option, so the loop can't limit what it may change. Update it: agy update"
    echo "This Antigravity CLI is too old (no --settings option): agy update" >>"$out.err"
    return 1
  fi
  margs=()
  eargs=(--settings "$(agy_settings "$mode")" --output-format json)
  if [ -n "${AGENT_SCHEMA:-}" ]; then eargs+=(--json-schema "$AGENT_SCHEMA"); fi
  if [ "$mode" = write ]; then
    eargs+=(--mode accept-edits)
    prompt="$(cat "$pf")

Your tools in this run: you can read and edit files inside the current folder only. You can't run shell commands; the loop runs the checks after you finish. Trying to write anywhere else ends the run."
  else
    prompt="$(cat "$pf")

Your tools in this run: you can't change files or run shell commands. Reply with text only."
  fi
  if [ -n "$AGY_MODEL_ARGS" ]; then read -r -a margs <<<"$AGY_MODEL_ARGS"; fi
  if [ -n "$AGY_EXTRA_ARGS" ]; then read -r -a extra <<<"$AGY_EXTRA_ARGS"; eargs+=("${extra[@]}"); fi
  (cd "$P" && with_timeout "$secs" "$AGY_BIN" -p "$prompt" ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"} \
     >"$out.raw" 2>"$out.err" </dev/null) || rc=$?
  if grep 'auto-denied' "$out.err" >/dev/null 2>&1; then
    log "Antigravity stopped: it tried something this step doesn't allow (see the .out.err file)."
    return 1
  fi
  # A failed run with an explanation isn't retried: it would fail again.
  if ! has_text "$out.raw" && { [ "$rc" -eq 0 ] || ! has_text "$out.err"; }; then
    rc=0
    log "Antigravity printed nothing; retrying inside a pseudo-terminal."
    if is_macos; then
      (cd "$P" && with_timeout "$secs" script -q /dev/null "$AGY_BIN" -p "$prompt" \
         ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"} >"$out.tty" 2>>"$out.err" </dev/null) || rc=$?
    else
      (cd "$P" && with_timeout "$secs" script -qec \
         "$(printf '%q ' "$AGY_BIN" -p "$prompt" ${margs[@]+"${margs[@]}"} ${eargs[@]+"${eargs[@]}"})" /dev/null \
         >"$out.tty" 2>>"$out.err" </dev/null) || rc=$?
    fi
    strip_ansi <"$out.tty" >"$out.raw" 2>/dev/null || true
  fi
  return "$rc"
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

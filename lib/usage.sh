# lib/usage.sh — tokens per step, and what to do when an agent can't run.
# Sourced by bin/loop after lib/watch.sh. bash 3.2 compatible.
#
# .loop/usage.tsv: time, item, step, agent, input tokens (cached ones
# included; agy-fallback = Antigravity's fallback model), cached input, output, Claude's own cost estimate in dollars.
# .loop/tmp/last-error (git-ignored): KIND, AGENT and MSG of the last failed
# step; removed by the next step that works.

usage_add() { # tag agent out-file
  local i o
  i=$(agent_meta "$3" IN)
  o=$(agent_meta "$3" OUT)
  if [ "${i:-0}" = 0 ] && [ "${o:-0}" = 0 ]; then return 0; fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$(cur_get ITEM)" "$1" "$2" \
    "$i" "$(agent_meta "$3" CACHED)" "$o" "$(agent_meta "$3" COST)" >>"$P/.loop/usage.tsv"
}

# Totals per agent, for lines that start with a prefix (a date, or nothing).
usage_totals() { # prefix
  [ -s "$P/.loop/usage.tsv" ] || return 0
  PRE=$1 CL=$CLAUDE_LABEL CX=$CODEX_LABEL AG=$AGY_LABEL perl -ne '
    BEGIN { %L = (claude => $ENV{CL}, codex => $ENV{CX}, agy => $ENV{AG}, "agy-fallback" => "Antigravity fallback model") }
    chomp; next unless index($_, $ENV{PRE}) == 0;
    my @f = split /\t/, $_, -1; next if @f < 8;
    my $t = $T{$f[3]} ||= [0, 0, 0, 0, 0];
    $t->[0]++; $t->[1] += $f[4] || 0; $t->[2] += $f[5] || 0; $t->[3] += $f[6] || 0; $t->[4] += $f[7] || 0;
    END {
      sub k { my $n = shift; $n >= 1e6 ? sprintf("%.1fM", $n / 1e6) : $n >= 1000 ? sprintf("%.0fk", $n / 1000) : $n }
      for (sort keys %T) { my $t = $T{$_};
        printf "%s: %d step%s, %s tokens in (%d%% cached), %s out%s\n", $L{$_} || $_, $t->[0], $t->[0] == 1 ? "" : "s",
          k($t->[1]), $t->[1] ? 100 * $t->[2] / $t->[1] : 0, k($t->[3]), $t->[4] ? sprintf(", about \$%.2f at API prices", $t->[4]) : "" }
    }' "$P/.loop/usage.tsv"
}

# loop usage [project]: per agent (today, total) and per item.
cmd_usage() {
  resolve_project "${1:-.}"
  [ -s "$P/.loop/usage.tsv" ] || { echo "No usage recorded yet for $PNAME."; return 0; }
  printf 'Today\n'
  usage_totals "$(today)" | sed 's/^/  /'
  printf 'Since the start\n'
  usage_totals "" | sed 's/^/  /'
  printf 'Per item (tokens in / out)\n'
  awk -F'\t' '{ i = $2 == "" ? "-" : $2; if (!(i in n)) order[++c] = i; n[i]++; a[i] += $5; b[i] += $7 }
    END { for (x = 1; x <= c; x++) { i = order[x]; printf "  %-7s %3d steps  %9.0fk / %.0fk\n", i, n[i], a[i] / 1000, b[i] / 1000 } }' "$P/.loop/usage.tsv"
  echo "Dollar amounts are Claude Code's own estimate. On a subscription you aren't billed per token."
}

# ---- when an agent can't run ----

step_error_set() { # agent-label out-file
  local k
  k=$(agent_meta "$2" KIND)
  case $k in ''|ok) k=error ;; esac
  printf 'KIND=%s\nAGENT=%s\nMSG=%s\n' "$k" "$1" "$(agent_meta "$2" MSG)" >"$P/.loop/tmp/last-error"
}
step_error_clear() { rm -f "$P/.loop/tmp/last-error"; }
step_error() { sed -n "s/^$1=//p" "$P/.loop/tmp/last-error" 2>/dev/null | head -n 1 || true; } # KIND|AGENT|MSG

# One sentence for the user.
step_error_text() {
  local a m
  a=$(step_error AGENT)
  m=$(step_error MSG)
  case $(step_error KIND) in
    limit) printf '%s reached its usage limit or is overloaded (%s)' "$a" "$m" ;;
    auth) printf '%s needs you to sign in again (%s)' "$a" "$m" ;;
    timeout) printf '%s ran out of time' "$a" ;;
    '') printf 'see .loop/loop.log' ;;
    *) printf '%s failed: %s' "$a" "${m:-see .loop/loop.log}" ;;
  esac
}

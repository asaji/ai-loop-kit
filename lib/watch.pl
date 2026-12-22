# lib/watch.pl — the live view behind `loop watch`: who is working, on what,
# and how the item's rounds went. Reads the project's files; changes nothing.
# Usage: perl watch.pl live|once <project> | demo
use strict; use warnings; use utf8;
use Encode qw(decode);
binmode STDOUT, ':encoding(UTF-8)';
$| = 1;

my ($mode, $P) = @ARGV;
$P = decode('UTF-8', $P) if defined $P;
my %LABEL = map { $_->[0] => decode('UTF-8', $ENV{$_->[1]} || $_->[2]) }
  (['claude', 'CLAUDE_LABEL', 'Claude Code'], ['codex', 'CODEX_LABEL', 'Codex'], ['agy', 'AGY_LABEL', 'Antigravity']);
my %COLOR = (claude => 208, codex => 78, agy => 75);
my @SPIN = split //, '⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏';

# ---- state ----

sub slurp {
  my ($f) = @_;
  open my $h, '<', $f or return '';
  local $/; my $s = <$h>; close $h;
  $s = decode('UTF-8', defined $s ? $s : '');
  $s =~ s/\r//g;
  $s =~ s/[^\n\t\x20-\x7e\x{a0}-\x{ffff}]//g;   # no escape sequences from files
  return $s;
}
sub kv { my ($s, $k, $d) = @_; return $s =~ /^$k=(.*?)[ \t]*$/m && length $1 ? $1 : $d; }

sub read_state {
  my $env = slurp("$P/project.env");
  my $cur = slurp("$P/.loop/current");
  my $act = slurp("$P/.loop/tmp/activity");
  (my $name = $P) =~ s{.*/}{};
  my %s = (name => $name, orch => kv($env, 'ORCHESTRATOR', 'claude'),
    A => kv($env, 'WORKER_A', 'claude'), B => kv($env, 'WORKER_B', 'agy'),
    max => kv($env, 'MAX_ROUNDS', 3), code => kv($env, 'TYPE', 'research') eq 'code',
    item => kv($cur, 'ITEM', ''), done => kv($cur, 'ROUND', 0), builder => kv($cur, 'BUILDER', 'A'),
    status => (split /\n/, slurp("$P/.loop/status") . "\n")[0] || '', who => '', what => '', start => 0, rounds => []);
  my $pid = kv($act, 'PID', 0);
  if ($pid =~ /^\d+$/ && $pid && (kill(0, $pid) || $!{EPERM})) {
    $s{who} = kv($act, 'WHO', ''); $s{what} = kv($act, 'WHAT', ''); $s{start} = kv($act, 'START', time);
  }
  my @hist = map { [split /\t/] } split /\n/, slurp("$P/.loop/history.tsv");
  if ($s{item}) {
    ($s{title}) = slurp("$P/AGENDA.md") =~ /^- \[.\] \Q$s{item}\E \|.*\| *(.+?) *$/m;
    my @v;
    for my $h (@hist) {
      next unless defined $h->[3] && $h->[2] eq $s{item};
      @v = () if $h->[1] eq 'planned';
      push @v, [$1, $2, $3] if $h->[1] eq 'reviewed' && $h->[3] =~ /^r(\d+) (\w+) must-fix=(\d+)/;
    }
    my %audit = map { $_->[0] => $_ } @v;
    for my $n (1 .. $s{done} + 1) {
      my $f = "$P/reviews/" . lc($s{item}) . "-r$n-checks.md";
      my ($c) = $s{code} ? slurp($f) =~ /.*^RESULT: (\w+)/ms : ();
      # A file from before this item was (re)planned, or from a build still running, isn't this round's.
      $c = undef if $n > $s{done} && $s{who} =~ /^(?:\Q$s{builder}\E|checks)$/;
      push @{$s{rounds}}, {n => $n, checks => $c, audit => $audit{$n}} if $c || $audit{$n};
    }
  } else {
    my ($l) = reverse grep { ($_->[1] || '') eq 'closed' } @hist;
    $s{last} = "$l->[2] ($l->[3])" if $l;
  }
  my ($open) = slurp("$P/DECISIONS.md") =~ /^## Open[^\n]*\n(.*?)(?=^## |\z)/ms;
  my @q = ($open || '') =~ /^### (D-\d+) *\[BLOCKING\]/mg;
  $s{questions} = \@q;
  return \%s;
}

# A made-up item that walks through every stage.
my $T0 = time;
sub demo_state {
  my @steps = (
    [4, 'orchestrator', 'planning the next item', 0, []],
    [7, 'A', 'A-001 r1: drafting', 0, []],
    [3, 'checks', 'running the checks', 0, []],
    [6, 'B', 'A-001 r1: auditing', 0, [{n => 1, checks => 'pass'}]],
    [4, '', '', 1, [{n => 1, checks => 'pass', audit => [1, 'REVISE', 2]}]],
    [7, 'A', 'A-001 r2: revising after review', 1, [{n => 1, checks => 'pass', audit => [1, 'REVISE', 2]}]],
    [3, 'checks', 'running the checks', 1, [{n => 1, checks => 'pass', audit => [1, 'REVISE', 2]}]],
    [6, 'B', 'A-001 r2: auditing', 1, [{n => 1, checks => 'pass', audit => [1, 'REVISE', 2]}, {n => 2, checks => 'pass'}]],
    [5, '', '', 2, [{n => 1, checks => 'pass', audit => [1, 'REVISE', 2]}, {n => 2, checks => 'pass', audit => [2, 'PASS', 0]}]],
  );
  my $total = 0; $total += $_->[0] for @steps;
  my $t = (time - $T0) % $total;
  my $st;
  my $start = time - $t;
  for (@steps) { $st = $_; last if $t < $_->[0]; $t -= $_->[0]; $start += $_->[0]; }
  return {name => 'demo', orch => 'claude', A => 'codex', B => 'agy', max => 3, code => 1, builder => 'A',
    item => 'A-001', title => 'Add a dark mode switch', who => $st->[1], what => $st->[2], start => $start,
    done => $st->[3], rounds => $st->[4], questions => [], status => 'approved'};
}

# ---- drawing ----

my (@G, $W, $H);
sub put { # row col text style
  my ($r, $c, $t, $st) = @_;
  for my $ch (split //, $t) {
    $G[$r][$c] = [$ch, $st || ''] if $c >= 0 && $c < $W;
    $c++;
  }
}
sub cut { my ($t, $n) = @_; return length $t > $n ? substr($t, 0, $n > 1 ? $n - 1 : 0) . '…' : $t; }
sub center { my ($r, $x, $w, $t, $st) = @_; $t = cut($t, $w); put($r, $x + int(($w - length $t) / 2), $t, $st); }

sub box { # row col width title agent status active
  my ($r, $x, $w, $title, $agent, $status, $on) = @_;
  my $c = "38;5;" . ($COLOR{$agent} || 250);
  my $edge = $on ? "1;$c" : '2';
  my ($tl, $h, $tr, $v, $bl, $br) = $on ? split(//, '┏━┓┃┗┛') : split(//, '╭─╮│╰╯');
  put($r, $x, $tl . $h x ($w - 2) . $tr, $edge);
  for (1 .. 3) { put($r + $_, $x, $v, $edge); put($r + $_, $x + $w - 1, $v, $edge); }
  put($r + 4, $x, $bl . $h x ($w - 2) . $br, $edge);
  center($r + 1, $x + 1, $w - 2, $title, $on ? '1' : '2');
  center($r + 2, $x + 1, $w - 2, $LABEL{$agent} || $agent, $c);
  center($r + 3, $x + 1, $w - 2, $status, $on ? '1' : '2');
}

# A path of cells with dots travelling along it when on.
sub path {
  my ($cells, $on, $f, $color) = @_;
  put($_->[0], $_->[1], $_->[2], '2') for @$cells;
  return unless $on;
  for (my $i = $f % 6; $i < @$cells; $i += 6) { put($cells->[$i][0], $cells->[$i][1], '●', "1;38;5;$color"); }
}

sub elapsed { my $s = time - $_[0]; $s = 0 if $s < 0; return $s < 60 ? "${s}s" : int($s / 60) . 'm ' . ($s % 60) . 's'; }

sub draw {
  my ($s, $f) = @_;
  @G = ();
  my $sp = $SPIN[$f % @SPIN];
  my $b = $s->{builder}; my $a = $b eq 'A' ? 'B' : 'A';
  my $who = $s->{who};
  my $round = $s->{done} + 1; $round = $s->{max} if $round > $s->{max};
  my $last = $s->{rounds}[-1];
  my $verdict = $last && $last->{audit} && $last->{n} == $s->{done} ? $last->{audit}[1] : '';
  $round = $s->{done} if $verdict && !$who;   # between steps: the round just audited
  my $revising = $who eq $b && $s->{done} > 0;
  my $auditing = $who eq $a;
  my %st = (A => 'idle', B => 'idle');
  if ($s->{item}) { $st{$b} = 'builder'; $st{$a} = 'auditor'; }
  $st{$b} = $sp . ($revising ? ' revising' : ' building') if $who eq $b;
  $st{$a} = "$sp auditing" if $auditing;
  my $ost = $who eq 'orchestrator' ? "$sp working" : @{$s->{questions}} ? 'has a question for you' : $who ? 'waiting for the result' : 'with you';
  my $oon = $who eq 'orchestrator' || !$who;

  my $r = 0;
  put($r, 1, cut($s->{name}, $W - 18), '1');
  if ($s->{item}) { my $t = "round $round of $s->{max}"; put($r, $W - length($t) - 1, $t, '2'); }
  $r++;
  put($r, 1, cut($s->{item} ? "$s->{item}  " . ($s->{title} || '') : 'No item in progress' . ($s->{last} ? ". Last closed: $s->{last}" : ''), $W - 2), '2');
  $r += 2;

  if ($W >= 48) {
    my $bw = int(($W - 10) / 2); $bw = 28 if $bw > 28;
    my $lx = 1; my $rx = $W - $bw - 1;
    my $ow = $bw > 26 ? $bw : 26; my $ox = int(($W - $ow) / 2);
    my %x = (A => $lx, B => $rx);
    box($r, $ox, $ow, 'ORCHESTRATOR', $s->{orch}, $ost, $oon);
    $r += 5;
    my $mid = int($W / 2);
    my %cx = (A => $lx + int($bw / 2), B => $rx + int($bw / 2));
    my %down;
    for my $k ('A', 'B') {
      my $dir = $k eq 'A' ? -1 : 1; my @p = ([$r, $mid, '┴']);
      for (my $c = $mid + $dir; $c != $cx{$k}; $c += $dir) { push @p, [$r, $c, '─']; }
      push @p, [$r, $cx{$k}, $k eq 'A' ? '╭' : '╮'], [$r + 1, $cx{$k}, '│'];
      $down{$k} = \@p;
    }
    path($down{$a}, 0, $f, 0);
    path($down{$b}, $who eq $b && !$revising, $f, $COLOR{$s->{orch}} || 250);
    $r += 2;
    box($r, $x{$_}, $bw, "WORKER $_", $s->{$_}, $st{$_}, $who eq $_) for 'A', 'B';
    # Work goes builder -> auditor for an audit, findings come back for a revision.
    my @cells = map { [$r + 2, $_, '─'] } $lx + $bw + 1 .. $rx - 2;
    my $right = $auditing ? $b eq 'A' : $a eq 'A';
    @cells = reverse @cells if !$right;
    path(\@cells, $auditing || $revising, $f, $COLOR{$s->{$auditing ? $b : $a}} || 250);
    if ($auditing || $revising) {
      put($r + 2, $right ? $rx - 2 : $lx + $bw + 1, $right ? '▸' : '◂', '1');
    }
    $r += 6;
  } else {
    for (['orch', 'Orchestrator', $ost, $oon], ['A', 'Worker A', $st{A}, $who eq 'A'], ['B', 'Worker B', $st{B}, $who eq 'B']) {
      my ($k, $n, $t, $on) = @$_;
      put($r, 1, $on ? '●' : '○', "38;5;" . ($COLOR{$s->{$k}} || 250));
      put($r, 3, $n, $on ? '1' : '2');
      put($r, 16, cut($LABEL{$s->{$k}} || $s->{$k}, $W - 17), "38;5;" . ($COLOR{$s->{$k}} || 250));
      put($r + 1, 3, cut($t, $W - 4), $on ? '1' : '2');
      $r += 2;
    }
    $r++;
  }

  if ($s->{item}) {
    my $stage = $who eq 'checks' ? 'checks' : $auditing ? 'audit' : $revising ? 'revise' : $who eq $b ? 'build'
      : $who eq 'orchestrator' ? ($s->{done} ? 'close' : 'plan') : $verdict eq 'PASS' ? 'close' : $verdict eq 'REVISE' ? 'revise' : '';
    my $c = 1;
    for my $n ('plan', 'build', ($s->{code} ? 'checks' : ()), 'audit', 'revise', 'close') {
      put($r, $c, $n, $n eq $stage ? '1;7' : '2'); $c += length($n);
      put($r, $c, ' › ', '2') if $n ne 'close'; $c += 3;
    }
    $r += 2;
    for my $x (@{$s->{rounds}}) {
      put($r, 1, "Round $x->{n}", '2');
      my $c = 10;
      if ($x->{checks}) {
        my ($t, $cl) = $x->{checks} eq 'pass' ? ('✓ checks', 32) : $x->{checks} eq 'fail' ? ('✗ checks', 31) : ('- no checks', 2);
        put($r, $c, $t, $cl); $c += 12;
      }
      if (my $v = $x->{audit}) {
        my $t = $v->[1] eq 'PASS' ? '✓ audit passed' : $v->[2] ? "✗ audit: $v->[2] to fix" : '✗ audit: revise';
        put($r, $c, $t, $v->[1] eq 'PASS' ? 32 : 33);
      }
      $r++;
    }
    $r++ if @{$s->{rounds}};
  }

  my ($now, $nst);
  if ($who) {
    my $n = $who eq 'checks' ? 'Tests' : $LABEL{$s->{$who eq 'orchestrator' ? 'orch' : $who}} || $who;
    my $t = ' ' . elapsed($s->{start});
    ($now, $nst) = (cut("$sp $n: $s->{what}", $W - 2 - length $t) . $t, '1');
  } elsif (@{$s->{questions}}) {
    ($now, $nst) = ('Waiting for your answer: ' . join(', ', @{$s->{questions}}), '1;33');
  } elsif (!$s->{item}) { ($now, $nst) = ('Tell the orchestrator what to do next.', '2');
  } elsif ($verdict eq 'PASS') { ($now, $nst) = ('Audit passed. The orchestrator is wrapping up with you.', '1;32');
  } elsif ($verdict && $s->{done} >= $s->{max}) { ($now, $nst) = ('Round limit reached. The orchestrator will ask you what to do.', '1;33');
  } else { ($now, $nst) = ('The orchestrator has the next step.', '2'); }
  put($r, 1, cut($now, $W - 2), $nst);

  my @out;
  for my $row (@G) {
    my ($line, $cur) = ('', '');
    for my $i (0 .. $W - 1) {
      my ($ch, $st) = $row && $row->[$i] ? @{$row->[$i]} : (' ', '');
      if ($mode ne 'once' && $st ne $cur) { $line .= "\e[0" . (length $st ? ";$st" : '') . 'm'; $cur = $st; }
      $line .= $ch;
    }
    $line =~ s/ +$//;
    push @out, $line . ($cur ne '' ? "\e[0m" : '');
  }
  return @out;
}

sub size {
  my ($h, $w) = `stty size 2>/dev/null` =~ /(\d+) (\d+)/;
  ($h, $w) = ($ENV{LINES} || 40, $ENV{COLUMNS} || 72) if !$w;
  $W = $w > 78 ? 78 : $w < 30 ? 30 : $w; $H = $h;
}

if ($mode eq 'once') {
  size();
  print "$_\n" for draw(read_state(), 0);
  exit 0;
}

die "loop watch needs a terminal (use --once for a single picture)\n" unless -t STDOUT;
my $resized = 1;
my $stop = 0;
$SIG{WINCH} = sub { $resized = 1 };
$SIG{$_} = sub { $stop = 1 } for qw(INT TERM HUP);
print "\e[?1049h\e[?25l";
my ($s, $read, $f) = (undef, 0, 0);
eval {
  while (!$stop) {
    if ($resized) { size(); $resized = 0; print "\e[2J"; }
    if ($mode eq 'demo') { $s = demo_state(); }
    elsif (time != $read) { $s = read_state(); $read = time; }
    my @l = draw($s, $f++);
    $#l = $H - 1 if @l > $H;
    print "\e[H", join("\r\n", map { "$_\e[K" } @l), "\e[J";
    select undef, undef, undef, $s->{who} ? 0.12 : 0.5;
  }
};
my $err = $@;
print "\e[?25h\e[?1049l";
unlink "$P/.loop/tmp/watch.pid" if $mode eq 'live';
die $err if $err;

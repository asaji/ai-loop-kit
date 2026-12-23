# lib/answer.pl — turn what an agent CLI printed in its JSON mode into plain
# files for the loop. Core Perl only (JSON::PP ships with Perl).
#   perl answer.pl <claude|codex|agy> <raw-output> <out-file> <exit-code>
# <out-file> gets the agent's final message as text (codex has already
# written it there with -o). Beside it:
#   <out-file>.data   the audit as JSON, when the answer is one (schema runs)
#   <out-file>.meta   KIND= ok | limit | auth | timeout | turns | error
#                     MSG=  the error in one line
#                     IN= CACHED= OUT= COST=   tokens (IN includes cached
#                     ones) and Claude's own cost estimate in dollars
# Output that isn't JSON (a custom command, an older CLI) is used as text.
use strict; use warnings;
use JSON::PP;

my ($agent, $raw, $out, $rc) = @ARGV;
my $json = JSON::PP->new->utf8->allow_nonref;
sub slurp { my $f = shift; open my $h, '<', $f or return ''; local $/; my $t = <$h>; defined $t ? $t : '' }
sub spew { my ($f, $t) = @_; open my $h, '>', $f or die "cannot write $f\n"; print $h $t; close $h }
sub obj { my $v = eval { $json->decode($_[0]) }; ref $v eq 'HASH' ? $v : undef }
sub bytes { my $t = shift; utf8::encode($t); $t }   # decoded text -> UTF-8 bytes
sub num { my $n = shift; defined $n && $n =~ /^[0-9.eE+-]+$/ ? $n + 0 : 0 }

# $answer, $err and $data hold decoded text; $text holds bytes.
my $text = slurp($raw);
my ($answer, $data, $err, $kind) = (undef, undef, '', '');
my ($in, $cached, $tout, $cost) = (0, 0, 0, '');
my $seen = 0;

if ($agent eq 'codex') {
  for (split /\n/, $text) {
    my $e = /^\s*\{/ ? obj($_) : undef or next;
    my $t = $e->{type} || '';
    if ($t eq 'turn.completed' && ref $e->{usage} eq 'HASH') {
      $seen = 1;
      $in += num($e->{usage}{input_tokens}); $cached += num($e->{usage}{cached_input_tokens});
      $tout += num($e->{usage}{output_tokens});
    } elsif ($t eq 'turn.failed') { $err = ref $e->{error} ? $e->{error}{message} : 'the turn failed' }
    elsif ($t eq 'error') { $err ||= $e->{message} || 'error' }
    elsif ($t eq 'item.completed' && ref $e->{item} eq 'HASH' && ($e->{item}{type} || '') eq 'agent_message') {
      $answer = $e->{item}{text};
    }
  }
  $err = '' if $seen && $rc == 0;           # a retried error that recovered
  my $file = slurp($out);
  if ($file =~ /\S/) { $answer = undef; $text = $file } elsif (!defined $answer) { $text = '' }
} else {
  my $o;
  # One object; through a pseudo-terminal there can be other lines around it.
  $o = obj($text) || (map { obj($_) || () } grep { /^\s*\{/ } reverse split /\n/, $text)[0];
  if ($o && ($agent eq 'claude' ? exists $o->{is_error} : exists $o->{status})) {
    my $u = ref $o->{usage} eq 'HASH' ? $o->{usage} : {};
    $cached = num($agent eq 'claude' ? $u->{cache_read_input_tokens} : $u->{cache_read_tokens});
    $in = num($u->{input_tokens});
    $in += $cached + num($u->{cache_creation_input_tokens});   # neither CLI counts cached ones in input_tokens
    $tout = num($u->{output_tokens});
    $data = $o->{structured_output} if ref $o->{structured_output} eq 'HASH';
    if ($agent eq 'claude') {
      $cost = num($o->{total_cost_usd});
      $answer = defined $o->{result} ? $o->{result} : '';
      my $sub = $o->{subtype} || '';
      if ($sub eq 'error_max_turns') { $kind = 'turns'; $err = 'it reached the turn limit (CLAUDE_MAX_TURNS) before finishing' }
      elsif ($o->{is_error} || $sub =~ /^error/) { $err = $answer =~ /\S/ ? $answer : $sub || 'error' }
    } else {
      $answer = defined $o->{response} ? $o->{response} : '';
      $err = $o->{error} || "status $o->{status}" if $o->{status} ne 'SUCCESS';
    }
  }
}

$answer = defined $answer ? bytes($answer) : $text;
$err = bytes($err);
if (!$data) {                               # codex answers a schema with JSON text
  (my $t = $answer) =~ s/\A\s*```(?:json)?\s*\n(.*)\n```\s*\z/$1/s;
  my $o = $t =~ /^\s*\{/ ? obj($t) : undef;
  $data = $o if $o && defined $o->{verdict} && defined $o->{audit};
}

if ($rc != 0 && $err !~ /\S/) {
  if ($rc == 142) { $kind = 'timeout'; $err = 'it ran out of time and was stopped' }
  else {
    my @l = grep { /\S/ } split /\n/, slurp("$out.err");
    $err = @l ? join ' ', @l[($#l > 2 ? $#l - 2 : 0) .. $#l] : "it stopped with exit code $rc";
  }
}
# Only error text is matched, never an answer, which may discuss such things.
if ($err =~ /\S/ && !$kind) {
  $kind = $err =~ /(?:usage|session|weekly|daily|hourly|rate|request|spend\w*|token)[ _-]?limit|hit your .{0,40}limit|too many requests|\b429\b|quota|resource.?exhausted|overloaded|at capacity|credit balance|out of credits/i ? 'limit'
    : $err =~ /not logged in|log ?in again|sign(?:ed)? ?in again|signed out|please (?:run )?.{0,12}log ?in|authenticat|unauthori[sz]ed|\b401\b|invalid api key|oauth token|token (?:has )?expired/i ? 'auth'
    : 'error';
}
$kind ||= 'ok';
(my $msg = $err) =~ s/\s+/ /g;
$msg =~ s/^ | $//g;
$msg = $1 if $msg =~ /^(.{300})/s;

spew($out, $answer =~ /\n\z/ || $answer !~ /\S/ ? $answer : "$answer\n");
unlink "$out.data";
spew("$out.data", JSON::PP->new->utf8->canonical->encode($data)) if $data;
spew("$out.meta", "KIND=$kind\nMSG=$msg\nIN=$in\nCACHED=$cached\nOUT=$tout\nCOST=$cost\n");
exit($kind eq 'ok' ? 0 : 1);

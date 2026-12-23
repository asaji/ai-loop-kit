# lib/audit.pl — write an audit that came back as data (prompts/audit.schema.json)
# as the review file's text. The loop, not the auditor, decides the verdict:
# PASS needs no must-fix finding and no "done when" point that isn't met.
#   perl audit.pl <answer.data> [done-when file]
use strict; use warnings;
use JSON::PP;
binmode STDOUT, ':utf8';
my ($file, $done) = @ARGV;
open my $h, '<', $file or die "cannot read $file\n";
my $d = JSON::PP->new->utf8->decode(do { local $/; <$h> });
my $audit = $d->{audit};
$audit =~ s/^##\s*(?:Verdict|Done when)\b.*//ims;
$audit =~ s/^\W*(?:MUST[_ -]?FIX|VERDICT)\W*:.*$//gim;
$audit =~ s/\s+\z//;
my $must = $d->{must_fix} =~ /^\d+$/ ? $d->{must_fix} : 0;
my $found = () = $audit =~ /^#+.*\[MUST-FIX\]/gm;
$must = $found if $found > $must;

my @want;
if ($done && open my $w, '<:utf8', $done) { while (<$w>) { push @want, [$1, $2] if /^(\d+)\.\s+(.*\S)/ } }
my %got = map { ref $_ eq 'HASH' && "$_->{number}" =~ /(\d+)/ ? ($1 => $_) : () } @{ref $d->{done_when} eq 'ARRAY' ? $d->{done_when} : []};
my $unmet = 0;
print "$audit\n";
if (@want) {
  print "\n## Done when\n";
  for (@want) {
    my ($n, $text) = @$_;
    my $g = $got{$n};
    my $s = $g ? $g->{status} : '';
    $unmet++ if $s eq 'not_met';
    my $label = $s eq 'met' ? 'MET' : $s eq 'not_met' ? 'NOT MET' : "CAN'T TELL";
    my $why = $g && $g->{evidence} =~ /\S/ ? $g->{evidence} : 'the auditor gave no evidence';
    $why =~ s/\s+/ /g;
    print "- $n. $label: $text ($why)\n";
  }
}
$must = $unmet if $unmet > $must;
my $pass = $must == 0 && uc($d->{verdict}) eq 'PASS';
print "\n## Verdict\nMUST_FIX: $must\nVERDICT: ", ($pass ? 'PASS' : 'REVISE'), "\n";

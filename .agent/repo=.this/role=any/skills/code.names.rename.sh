#!/usr/bin/env bash
######################################################################
# .what = rename many names at once, in the files named, by a list of pairs
#
# .why  = `sedreplace` takes one pattern a call, and a prior plan for each. a file split or a
#         family rename moves tens of names together, and a run cut between two of them leaves
#         code that calls a name no file declares. here every pair lands in one act per file
#
# usage:
#   rhx code.names.rename --pairs .temp/pairs.tsv --in src/a.sh --in src/b.sh               # plan
#   rhx code.names.rename --pairs .temp/pairs.tsv --in src/a.sh --in src/b.sh --mode apply
#
#   the pairs file: "<old><TAB><new>" per line, each a literal, applied top to bottom.
#     a line that opens with `#` is a comment. an <old> that is a plain name (letters, digits,
#     `_`) is matched whole: `g` never touches `log`. `restore_*` is every name that starts so,
#     its head alone replaced. any other <old> is matched as it is typed
#
# guarantee:
#   - writes only the files named by --in, each inside this repo, and never a link
#   - plan by default: it prints how many times each pair would land, and writes naught
#   - each file is written whole beside itself, then renamed over: a cut run leaves it old or new.
#     a file with no final newline gains one
#   - a pair that lands nowhere is named, exit 2: a typo in the list never reads as done
######################################################################
set -uo pipefail

fail() { echo "✋ ConstraintError: $1" >&2; [[ -n "${2:-}" ]] && echo "   └─ fix: $2" >&2; exit 2; }

PAIRS="" MODE=plan
FILES=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 0 ;;
    --pairs|--in|--mode|--repo|--role|--skill) [[ $# -ge 2 ]] || fail "$1 needs a value" "see: rhx code.names.rename --help" ;;
  esac
  case "$1" in
    --pairs) PAIRS="$2"; shift 2 ;;
    --in) FILES+=("$2"); shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    --repo|--role|--skill) shift 2 ;;
    --) shift ;;
    *) fail "unknown argument '$1'" "see: rhx code.names.rename --help" ;;
  esac
done

[[ "$MODE" == plan || "$MODE" == apply ]] || fail "--mode takes plan or apply, got '$MODE'"
[[ -f "$PAIRS" ]] || fail "no pairs file at '$PAIRS'" "--pairs <file of old<TAB>new lines>"
[[ "${#FILES[@]}" -gt 0 ]] || fail "no file named" "--in <file>, once per file"

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || fail "this is no git repo"
for f in "${FILES[@]}"; do
  [[ -f "$f" && ! -L "$f" ]] || fail "'$f' is no plain file"
  [[ "$(realpath -- "$f")" == "$ROOT"/* ]] || fail "'$f' sits outside this repo"
done

echo "🔤 code.names.rename --mode $MODE"
landed="$(mktemp -d)" || exit 1
trap 'rm -rf -- "$landed"' EXIT

for f in "${FILES[@]}"; do
  tmp="$f.rename.$$"
  perl -Mstrict -Mwarnings -e '
    my ($pairs, $file, $out, $tally) = @ARGV;
    open(my $p, "<", $pairs) or die "$pairs: $!";
    my @pairs;
    while (my $l = <$p>) {
      chomp $l;
      next if $l =~ /^#/ || $l !~ /\t/;
      my ($old, $new) = split(/\t/, $l, 2);
      push @pairs, [$old, $new];
    }
    open(my $h, "<", $file) or die "$file: $!";
    local $/; my $text = <$h>;
    $text .= "\n" if $text !~ /\n\z/;
    open(my $t, ">", $tally) or die "$tally: $!";
    for my $pair (@pairs) {
      my ($old, $new) = @$pair;
      my $re = $old =~ /^\w+$/ ? qr/(?<![\w])\Q$old\E(?![\w])/
             : $old =~ /^(\w+)\*$/ ? qr/(?<![\w])\Q$1\E/ : qr/\Q$old\E/;
      my $n = ($text =~ s/$re/$new/g) || 0;
      print $t "$n\t$old\t$new\n";
    }
    open(my $o, ">", $out) or die "$out: $!";
    print $o $text;
    close($o) or die "$out: $!";
  ' "$PAIRS" "$f" "$tmp" "$landed/$(printf '%s' "$f" | sha256sum | cut -c1-16)" || { rm -f -- "$tmp"; echo "💥 MalfunctionError: $f could not be rewritten" >&2; exit 1; }
  if [[ "$MODE" == apply ]]; then
    chmod --reference="$f" "$tmp" && mv -f -- "$tmp" "$f" || { rm -f -- "$tmp"; echo "💥 MalfunctionError: $f could not be replaced" >&2; exit 1; }
  else
    rm -f -- "$tmp"
  fi
done

awk -F'\t' '{ k = $2 "\t" $3; if (!(k in n)) order[++c] = k; n[k] += $1 }
  END { for (i = 1; i <= c; i++) { split(order[i], a, "\t"); print "   ├─ " n[order[i]] " · " a[1] " → " a[2] } }' "$landed"/*

none="$(awk -F'\t' '{ k = $2; if (!(k in n)) order[++c] = k; n[k] += $1 } END { for (i = 1; i <= c; i++) if (n[order[i]] == 0) printf "%s ", order[i] }' "$landed"/*)"
[[ -n "$none" ]] && { echo "   └─ ✋ landed nowhere: $none"; exit 2; }
[[ "$MODE" == plan ]] && echo "   └─ naught written; the same line with --mode apply lands it"
[[ "$MODE" == apply ]] && echo "   └─ written: ${#FILES[@]} file(s)"
exit 0

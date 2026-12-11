#!/usr/bin/env bash
######################################################################
# .what = scan every installed apt package on this box against osv.dev, and
#         list each source package with a known vuln at its installed version
#
# .why  = `vulns.search` answers one package; this answers "what holes does
#         this box have right now", in one call, and names the version apt
#         would install to close each
#
# usage:
#   rhx vulns.scan                                # this box, its ubuntu release
#   rhx vulns.scan --ecosystem Ubuntu:24.04:LTS   # name the osv ecosystem
#
# guarantee:
#   - READ-ONLY, no root: dpkg-query, apt-cache policy, https POSTs to osv.dev
#   - asks by SOURCE package + source version, which is how ubuntu's osv
#     records key a package
#   - packages from a vendor repo are listed apart: osv rarely carries them,
#     so their 0 is no proof (see vulns.search, .coverage)
#   - exit 0 once every batch answered, whatever it found; exit 1 on a network
#     or api fault; exit 2 on bad input
######################################################################

set -uo pipefail

readonly OSV_BATCH="https://api.osv.dev/v1/querybatch"

__help() {
  echo "🔭 vulns.scan — known vulnerabilities of every installed apt package, from osv.dev"
  echo ""
  echo "usage:"
  echo "  rhx vulns.scan [--ecosystem <eco>]"
  echo ""
  echo "inputs:"
  echo "  --ecosystem <eco>   the osv ecosystem of this box's distro"
  echo "                      default: Ubuntu:<VERSION_ID>:LTS, read from /etc/os-release"
  echo ""
  echo "example:"
  echo "  rhx vulns.scan"
  echo "  rhx vulns.search --name curl --ecosystem Ubuntu:24.04:LTS --installed   # one package, in full"
}

# .what = the osv ecosystem for this box's ubuntu release
__ecosystem_default() {
  local vid
  vid="$(. /etc/os-release 2>/dev/null && printf '%s' "${VERSION_ID:-}")"
  [[ "$vid" =~ ^[0-9]{2}\.04$ ]] || return 1
  printf 'Ubuntu:%s:LTS' "$vid"
}

main() {
  local eco=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --ecosystem) eco="${2:-}"; shift 2 ;;
      --help|-h) __help; return 0 ;;
      --repo|--role|--skill) shift 2 ;;
      *) echo "✋ ConstraintError: unknown arg: $1" >&2; echo "   fix: rhx vulns.scan --help" >&2; return 2 ;;
    esac
  done
  local tool
  for tool in curl jq dpkg-query apt-cache; do
    command -v "$tool" >/dev/null 2>&1 || { echo "✋ ConstraintError: $tool is absent from PATH — this box is not apt-based" >&2; return 2; }
  done
  if [[ -z "$eco" ]] && ! eco="$(__ecosystem_default)"; then
    echo "✋ ConstraintError: this box is no ubuntu LTS release, so no default ecosystem" >&2
    echo "   fix: rhx vulns.scan --ecosystem <eco>   # e.g. Debian:12" >&2
    return 2
  fi

  # every installed package, by source name + source version
  local tmp
  tmp="$(mktemp -d)" || { echo "💥 MalfunctionError: no temp dir" >&2; return 1; }
  trap 'rm -rf "$tmp"' RETURN
  dpkg-query -W -f='${db:Status-Abbrev}\t${source:Package}\t${source:Version}\t${Package}\n' 2>/dev/null |
    awk -F'\t' '$1 ~ /^ii/ {print $2 "\t" $3 "\t" $4}' > "$tmp/installed.tsv"
  cut -f1,2 "$tmp/installed.tsv" | sort -u > "$tmp/sources.tsv"
  local nsrc nbin
  nsrc="$(wc -l < "$tmp/sources.tsv")"
  nbin="$(wc -l < "$tmp/installed.tsv")"

  echo "🔭 vulns.scan --ecosystem $eco"
  echo "   ├─ installed: $nbin packages from $nsrc source packages"

  # ask osv in batches of 1000, the api's limit; results come back in query order
  split -l 1000 -d "$tmp/sources.tsv" "$tmp/batch."
  : > "$tmp/hits.tsv"
  local batch resp code
  for batch in "$tmp"/batch.*; do
    if ! resp="$(jq -R -s -c --arg e "$eco" '
        split("\n") | [ .[] | select(length > 0) | split("\t")
          | {package: {name: .[0], ecosystem: $e}, version: .[1]} ] | {queries: .}' "$batch" |
        curl -sS --max-time 60 -w '\n%{http_code}' -H 'Content-Type: application/json' -d @- "$OSV_BATCH" 2>&1)"; then
      echo "   └─ 💥 MalfunctionError: the request to osv.dev failed: $(tail -n 1 <<<"$resp")" >&2
      return 1
    fi
    code="$(tail -n 1 <<<"$resp")"
    resp="$(sed '$d' <<<"$resp")"
    if [[ "$code" == 400 ]]; then
      echo "   └─ ✋ ConstraintError: osv rejected the batch: $(jq -r '.message // .' <<<"$resp" 2>/dev/null | head -n 1)" >&2
      echo "      ⇒ is '$eco' an osv ecosystem name? https://ossf.github.io/osv-schema/#affectedpackage-field" >&2
      return 2
    fi
    if [[ "$code" != 200 ]]; then
      echo "   └─ 💥 MalfunctionError: osv.dev answered http $code" >&2
      return 1
    fi
    # pair each query line with its result: source, version, count of vulns
    # a result with a next_page_token has more than its page shows: mark it "+"
    paste "$batch" <(jq -r '.results[] | "\((.vulns // []) | length)\(if .next_page_token then "+" else "" end)"' <<<"$resp") |
      awk -F'\t' '$3 + 0 > 0' >> "$tmp/hits.tsv"
  done

  # where each source's binaries come from, and what apt would install
  local nhit
  nhit="$(wc -l < "$tmp/hits.tsv")"
  echo "   ├─ with a known vuln at the installed version: $nhit source packages"

  if [[ "$nhit" -eq 0 ]]; then
    echo "   └─ none known to osv.dev ✔"
  else
    echo "   └─ by count, most first"
    local n=0 src ver cnt bin cand origin branch leaf behind=0
    while IFS=$'\t' read -r src ver cnt; do
      n=$((n + 1))
      branch="├─"; leaf="│ "
      [[ $n -eq $nhit ]] && { branch="└─"; leaf="  "; }
      bin="$(awk -F'\t' -v s="$src" -v v="$ver" '$1 == s && $2 == v {print $3; exit}' "$tmp/installed.tsv")"
      cand="$(apt-cache policy "$bin" 2>/dev/null | awk -F': ' '/Candidate:/{print $2; exit}')"
      origin="$(apt-cache policy "$bin" 2>/dev/null |
        awk -v c="$cand" '/Version table:/{t=1; next} t && $0 ~ ("^ +(\\*\\*\\* )?" c " ") {getline; print $2, $3; exit}')"
      echo "      $branch $src $ver — $cnt vuln(s)"
      if [[ -n "$cand" && "$cand" != "(none)" ]] && dpkg --compare-versions "$cand" gt "$(dpkg-query -W -f='${Version}' "$bin" 2>/dev/null)"; then
        behind=$((behind + 1))
        echo "      $leaf └─ apt offers $cand${origin:+ ($origin)} — an upgrade closes some or all"
      else
        echo "      $leaf └─ apt offers no newer version — no fix published for this release yet"
      fi
    done < <(sort -t$'\t' -k3,3nr "$tmp/hits.tsv")
    echo ""
    echo "🌊 $nhit source package(s) with a known vuln; $behind of them have a newer version apt can install now"
    [[ $behind -gt 0 ]] && echo "   ⇒ see one in full: rhx vulns.search --name <src> --ecosystem $eco --version <ver>"
  fi

  # packages osv cannot see: from no ubuntu archive
  local vendor
  vendor="$(apt-cache policy $(cut -f3 "$tmp/installed.tsv") 2>/dev/null | awk '
    /^[^ ]/ {pkg=$1; sub(":$","",pkg); inst=""; next}
    /Installed:/ {inst=$2; next}
    /^ \*\*\* / {mark=1; next}
    mark && /^ +[0-9]+ / {mark=0; if ($2 !~ /(ubuntu\.com|pop-os\.org\/ubuntu)/ && $2 !~ /dpkg\/status/) print pkg " " inst " (" $2 ")"}
  ' | sort -u)"
  echo ""
  if [[ -z "$vendor" ]]; then
    echo "📦 every package came from an ubuntu archive — osv sees them all"
  else
    echo "📦 from outside the ubuntu archive — osv rarely has these; a 0 is no proof"
    sed 's/^/   • /' <<<"$vendor"
  fi
  return 0
}

main "$@"

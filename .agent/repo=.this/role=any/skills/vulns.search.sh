#!/usr/bin/env bash
######################################################################
# .what = search osv.dev for known vulnerabilities of one package, at one
#         version or at every version, in one or more ecosystems
#
# .why  = `rule.forbid.unchecked-dependency-vulns` asks each third-party install
#         "is there a known hole?". osv.dev aggregates github advisories, the
#         ubuntu + debian trackers, pypi, npm, go, crates, and more, so one query
#         answers what used to be a search across several sites
#
# usage:
#   rhx vulns.search --name xpra --ecosystem PyPI
#   rhx vulns.search --name lodash --ecosystem npm --version 4.17.20
#   rhx vulns.search --name xpra --ecosystem Debian --ecosystem Ubuntu
#   rhx vulns.search --name openssl --ecosystem Ubuntu:24.04:LTS --installed
#
# guarantee:
#   - READ-ONLY: https POSTs to api.osv.dev; no write to the box
#   - an ecosystem osv rejects fails loud, with the list of valid names
#   - exit 0 once every query answered, whatever it found; exit 1 on a network
#     or api fault; exit 2 on bad input, an ecosystem osv rejects included
#
# ⚠️ .coverage — osv.dev has only what a feed reports to it. a vendor who
#   publishes advisories on its own site alone (xpra.org: docs/SECURITY.md) shows
#   0 here. 📜 2026-12-06: xpra in Debian, Ubuntu, and PyPI → 0 known, while
#   SECURITY.md lists heap overflows fixed in 6.5.x. a 0 is "no record", never
#   "no hole"; such a vendor's own advisory page stays owed in the bundle's check
######################################################################

set -uo pipefail

readonly OSV_API="https://api.osv.dev/v1/query"
readonly OSV_ECOSYSTEMS_DOC="https://ossf.github.io/osv-schema/#affectedpackage-field"

__help() {
  echo "🔭 vulns.search — known vulnerabilities of one package, from osv.dev"
  echo ""
  echo "usage:"
  echo "  rhx vulns.search --name <pkg> --ecosystem <eco> [--ecosystem <eco> …] [--version <v> | --installed]"
  echo ""
  echo "inputs:"
  echo "  --name <pkg>        the package name, as the ecosystem spells it (required)"
  echo "  --ecosystem <eco>   an osv ecosystem: npm, PyPI, crates.io, Go, Debian, Ubuntu,"
  echo "                      Ubuntu:24.04:LTS, Debian:12, … (required, repeatable)"
  echo "                      the full list: $OSV_ECOSYSTEMS_DOC"
  echo "  --version <v>       only vulns that affect this version; absent = every version"
  echo "  --installed         use the version dpkg reports for --name (apt packages)"
  echo ""
  echo "example:"
  echo "  rhx vulns.search --name xpra --ecosystem Debian --installed"
}

main() {
  local name="" version="" installed=0 ecosystems=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) name="${2:-}"; shift 2 ;;
      --version) version="${2:-}"; shift 2 ;;
      --ecosystem) ecosystems+=("${2:-}"); shift 2 ;;
      --installed) installed=1; shift ;;
      --help|-h) __help; return 0 ;;
      --repo|--role|--skill) shift 2 ;;
      *) echo "✋ ConstraintError: unknown arg: $1" >&2; echo "   fix: rhx vulns.search --help" >&2; return 2 ;;
    esac
  done

  # reject bad input before any network call
  if [[ -z "$name" ]]; then
    echo "✋ ConstraintError: name the package with --name" >&2
    echo "   fix: rhx vulns.search --help" >&2
    return 2
  fi
  if [[ ${#ecosystems[@]} -eq 0 ]]; then
    echo "✋ ConstraintError: name at least one --ecosystem — osv needs it to tell 'xpra' on pypi from 'xpra' on debian" >&2
    echo "   valid names: $OSV_ECOSYSTEMS_DOC" >&2
    return 2
  fi
  if [[ -n "$version" && $installed -eq 1 ]]; then
    echo "✋ ConstraintError: --version and --installed both name a version; pass one" >&2
    return 2
  fi
  local tool
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 || { echo "✋ ConstraintError: $tool is absent from PATH" >&2; return 2; }
  done

  # the installed version, read from dpkg
  if [[ $installed -eq 1 ]]; then
    version="$(dpkg-query -W -f='${Version}' "$name" 2>/dev/null || true)"
    if [[ -z "$version" ]]; then
      echo "✋ ConstraintError: dpkg reports no installed '$name' — pass --version <v> instead" >&2
      return 2
    fi
  fi

  echo "🔭 vulns.search --name $name${version:+ --version $version}"
  local i last rc failed=0 rejected=0 total=0
  for i in "${!ecosystems[@]}"; do
    last=0; [[ $i -eq $((${#ecosystems[@]} - 1)) ]] && last=1
    SEARCH_COUNT=0
    __search_one "$name" "${ecosystems[$i]}" "$version" "$last"
    rc=$?
    [[ $rc -eq 2 ]] && rejected=1
    [[ $rc -eq 1 ]] && failed=1
    total=$((total + SEARCH_COUNT))
  done

  echo ""
  if [[ $rejected -eq 1 ]]; then
    echo "✋ ConstraintError: osv rejected an ecosystem name — fix it and rerun" >&2
    return 2
  fi
  if [[ $failed -eq 1 ]]; then
    echo "💥 MalfunctionError: an osv query did not answer — the total is partial ($total so far)" >&2
    return 1
  fi
  echo "🌊 $total known vuln(s) across ${#ecosystems[@]} ecosystem(s)"
  [[ $total -eq 0 ]] && echo "   ⇒ none known to osv.dev — an absence of records, never proof of no hole"
  return 0
}

# .what = query one ecosystem, every page; print its branch; set SEARCH_COUNT
__search_one() {
  local name="$1" eco="$2" version="$3" last="$4"
  local stem="├─" pad="│ "
  [[ "$last" -eq 1 ]] && { stem="└─"; pad="  "; }

  # page through osv's answer; a bound stops a runaway token loop
  local token="" page=0 body resp code vulns="[]"
  while :; do
    page=$((page + 1))
    body="$(jq -nc --arg n "$name" --arg e "$eco" --arg v "$version" --arg t "$token" '
      {package: {name: $n, ecosystem: $e}}
      + (if $v != "" then {version: $v} else {} end)
      + (if $t != "" then {page_token: $t} else {} end)')"
    if ! resp="$(curl -sS --max-time 30 -w '\n%{http_code}' -H 'Content-Type: application/json' \
      -d "$body" "$OSV_API" 2>&1)"; then
      echo "   $stem ✋ $eco — the request to osv.dev failed: $(tail -n 1 <<<"$resp")" >&2
      return 1
    fi
    code="$(tail -n 1 <<<"$resp")"
    resp="$(sed '$d' <<<"$resp")"
    if [[ "$code" == 400 ]]; then
      echo "   $stem ✋ $eco — osv rejected the query: $(jq -r '.message // .' <<<"$resp" 2>/dev/null | head -n 1)" >&2
      echo "   $pad   ⇒ is '$eco' an osv ecosystem name? the list: $OSV_ECOSYSTEMS_DOC" >&2
      return 2
    fi
    if [[ "$code" != 200 ]]; then
      echo "   $stem ✋ $eco — osv.dev answered http $code" >&2
      return 1
    fi
    vulns="$(jq -c --argjson prior "$vulns" '$prior + (.vulns // [])' <<<"$resp")"
    token="$(jq -r '.next_page_token // ""' <<<"$resp")"
    [[ -z "$token" || $page -ge 20 ]] && break
  done

  # one branch per vuln, newest first: id, cve, date, summary, fixed versions
  SEARCH_COUNT="$(jq 'length' <<<"$vulns")"
  echo "   $stem $eco: $SEARCH_COUNT known"
  # fields split on \x1f: a tab IFS is whitespace, so `read` would merge an empty
  # field into its neighbour and shift every column after it
  # an ecosystem with a release (Ubuntu:24.04:LTS) matches itself alone; a bare one
  # (Ubuntu) matches each of its releases
  jq -r --arg name "$name" --arg eco "$eco" '
    sort_by(.published // "") | reverse | .[] |
    [ .id,
      ([ (.aliases // [])[] | select(startswith("CVE-")) ] | join(",")),
      ((.published // "")[0:10]),
      ((.summary // .details // "no summary") | gsub("[\r\n\t\u001f]+"; " ") | .[0:100]),
      ([ .affected[]?
         | select(.package.name == $name)
         | select(.package.ecosystem == $eco or (.package.ecosystem | startswith($eco + ":")))
         | .ranges[]?.events[]? | .fixed // empty ] | unique | join(", "))
    ] | join("\u001f")' <<<"$vulns" |
  {
    local n=0 branch leaf
    while IFS=$'\x1f' read -r id cves date summary fixed; do
      n=$((n + 1))
      branch="├─"; leaf="│ "
      [[ $n -eq $SEARCH_COUNT ]] && { branch="└─"; leaf="  "; }
      echo "   $pad   $branch $id${cves:+ ($cves)} · $date"
      echo "   $pad   $leaf ├─ $summary"
      echo "   $pad   $leaf └─ fixed in: ${fixed:-not stated}"
    done
  }
  return 0
}

main "$@"

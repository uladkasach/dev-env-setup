#!/usr/bin/env bash
######################################################################
# .what = sign this repo's own firefox extension (keyhop) through mozilla,
#         unlisted, and pin the signed package into the firefox policy
#
# .why  = release firefox installs only a mozilla-signed extension, even by
#         policy. an UNLISTED signature is automatic and private: the package
#         never shows on addons.mozilla.org, and `1.3.1.firefox` ships it to
#         every box by `file:///` policy, the same channel as vimium
#   - only THIS skill needs the amo keys; a box gets the signed file, never a key
#   - the keys reach web-ext through its env (WEB_EXT_API_KEY/SECRET), never
#     argv (hazard.secrets-in-argv)
#   - web-ext runs via `pnpm dlx`, never `npx`/`npm`: on this box those two are
#     shell functions that route to pnpm, which refuses npx's own flags
#
# usage:
#   rhx firefox.addon.sign                    # plan: what would be signed
#   rhx firefox.addon.sign --mode apply       # sign, then pin it in policies.json
#   rhx firefox.addon.sign --owner <owner>    # the keyrack owner with the amo keys
#
# keys (once, by a human, from addons.mozilla.org → developer hub → api keys):
#   rhx keyrack set --owner ehmpath --org ahbode --env prep --key AMO_JWT_ISSUER
#   rhx keyrack set --owner ehmpath --org ahbode --env prep --key AMO_JWT_SECRET
#
# guarantee:
#   - idempotent: a source already signed at its manifest version is a no-op
#   - a changed source at an already-signed version is refused (exit 2):
#     mozilla never signs one version twice, so the manifest version must rise
#   - writes only `firefox/keyhop.signed/` and the keyhop entry of `policies.json`
#   - exit 0 = signed or current, 1 = malfunction, 2 = constraint
######################################################################

set -uo pipefail

MODE="plan"
OWNER="ehmpath"
WEB_EXT_VERSION="10.9.0"
ADDON_ID="keyhop@dev-env-setup"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) MODE="${2:-}"; shift 2 ;;
    --owner) OWNER="${2:-}"; shift 2 ;;
    --help|-h)
      echo "firefox.addon.sign — sign keyhop through mozilla (unlisted), pin it in the firefox policy"
      echo "  usage: rhx firefox.addon.sign [--mode plan|apply] [--owner <keyrack owner>]"
      echo "  keys:  AMO_JWT_ISSUER + AMO_JWT_SECRET, org ahbode, env prep (default owner: ehmpath)"
      echo "  then:  rhx grove.provision --what 1.3.1.firefox --mode apply"
      exit 0 ;;
    --repo|--role|--skill) shift 2 ;;
    *) echo "✋ ConstraintError: unknown arg: $1" >&2; echo "   fix: rhx firefox.addon.sign --help" >&2; exit 2 ;;
  esac
done

[[ "$MODE" == "plan" || "$MODE" == "apply" ]] || { echo "✋ ConstraintError: --mode must be plan or apply, got '$MODE'" >&2; exit 2; }
for tool in jq pnpm sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || { echo "✋ ConstraintError: $tool is not on PATH" >&2; exit 2; }
done

GITROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "✋ ConstraintError: run inside the dev-env-setup checkout" >&2; exit 2; }
FF_ASSETS="$GITROOT/src/grove.provision/1.system/1.3.browser/1.3.1.firefox/firefox"
SRC_DIR="$FF_ASSETS/keyhop"
SIGNED_DIR="$FF_ASSETS/keyhop.signed"
POLICY="$FF_ASSETS/policies.json"

[[ -f "$SRC_DIR/manifest.json" ]] || { echo "✋ ConstraintError: no keyhop source at $SRC_DIR" >&2; exit 2; }

####################################################################
# what is to be signed: the manifest version, and a hash of the source
####################################################################
VERSION="$(jq -r '.version' "$SRC_DIR/manifest.json")" || { echo "💥 MalfunctionError: could not read the manifest version" >&2; exit 1; }
SOURCE_SHA="$(cd "$SRC_DIR" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1)"
XPI_NAME="keyhop-$VERSION.xpi"
XPI="$SIGNED_DIR/$XPI_NAME"
SHA_FILE="$SIGNED_DIR/keyhop-$VERSION.source.sha256"
INSTALL_URL="file:///app/etc/firefox/keyhop/$XPI_NAME"

echo "🦊 firefox.addon.sign --mode $MODE"
echo "   ├─ addon:   $ADDON_ID"
echo "   ├─ version: $VERSION"
echo "   ├─ source:  ${SOURCE_SHA:0:12}…"

####################################################################
# lint — mozilla's own checks, the same ones its signer runs; needs no key,
# so a plan reports what a sign would reject before any key is read
####################################################################
lint_errfile="$(mktemp)" || exit 1
lint_out="$(pnpm dlx "web-ext@$WEB_EXT_VERSION" lint --source-dir "$SRC_DIR" --output json --no-input 2>"$lint_errfile")"
lint_errors="$(jq -r '.summary.errors // empty' <<<"$lint_out" 2>/dev/null)"
lint_warns="$(jq -r '.summary.warnings // empty' <<<"$lint_out" 2>/dev/null)"
if [[ -z "$lint_errors" ]]; then
  echo "   └─ 💥 web-ext lint gave no readable verdict" >&2
  { head -c 1500 <<<"$lint_out"; echo; tail -n 20 "$lint_errfile"; } | sed 's/^/      /' >&2
  rm -f "$lint_errfile"
  exit 1
fi
rm -f "$lint_errfile"
echo "   ├─ lint:    $lint_errors error(s), $lint_warns warn(s)"
jq -r '(.errors + .warnings)[] | "   │    · [\(._type)] \(.code): \(.message) (\(.file // "-"))"' <<<"$lint_out"
if [[ "$lint_errors" -ne 0 ]]; then
  echo "   └─ ✋ lint errors block the sign; fix them in $SRC_DIR" >&2
  exit 2
fi

####################################################################
# already signed at this version?
####################################################################
if [[ -f "$XPI" ]]; then
  if [[ "$(cat "$SHA_FILE" 2>/dev/null)" != "$SOURCE_SHA" ]]; then
    echo "   └─ ✋ $XPI_NAME is signed, and the source changed since" >&2
    echo "      ⇒ mozilla never signs one version twice" >&2
    echo "      fix: raise .version in $SRC_DIR/manifest.json, then re-run" >&2
    exit 2
  fi
  if [[ "$(jq -r --arg id "$ADDON_ID" '.policies.ExtensionSettings[$id].install_url // ""' "$POLICY")" == "$INSTALL_URL" ]]; then
    echo "   └─ ✔ already signed at $VERSION, and the policy pins it"
    exit 0
  fi
fi

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ would sign $XPI_NAME (unlisted) and pin it in policies.json"
  echo "      run: rhx firefox.addon.sign --mode apply"
  exit 0
fi

####################################################################
# sign — unless the package is already here and only the pin is owed
####################################################################
if [[ ! -f "$XPI" ]]; then
  # the keys, read from keyrack; stderr kept, since it names locked vs absent
  ISSUER="$(env -C "$GITROOT" rhx keyrack get --owner "$OWNER" --org ahbode --env prep --key AMO_JWT_ISSUER --unlock --value)" || ISSUER=""
  SECRET="$(env -C "$GITROOT" rhx keyrack get --owner "$OWNER" --org ahbode --env prep --key AMO_JWT_SECRET --unlock --value)" || SECRET=""
  if [[ -z "$ISSUER" || -z "$SECRET" ]]; then
    echo "   └─ ✋ the amo api keys are not readable from keyrack (owner $OWNER, org ahbode, env prep)" >&2
    echo "      ⇒ make them at addons.mozilla.org → developer hub → manage api keys, then:" >&2
    echo "        rhx keyrack set --owner $OWNER --org ahbode --env prep --key AMO_JWT_ISSUER" >&2
    echo "        rhx keyrack set --owner $OWNER --org ahbode --env prep --key AMO_JWT_SECRET" >&2
    echo "      ⇒ if they are set and the session is locked: rhx keyrack unlock --owner $OWNER --env prep" >&2
    exit 2
  fi

  ARTIFACTS="$(mktemp -d)" || { echo "💥 MalfunctionError: mktemp failed" >&2; exit 1; }
  trap 'rm -rf "$ARTIFACTS"' EXIT

  echo "   ├─ sign: web-ext@$WEB_EXT_VERSION sign --channel unlisted (mozilla signs in a minute or two)"
  if ! WEB_EXT_API_KEY="$ISSUER" WEB_EXT_API_SECRET="$SECRET" \
       pnpm dlx "web-ext@$WEB_EXT_VERSION" sign \
         --channel unlisted \
         --source-dir "$SRC_DIR" \
         --artifacts-dir "$ARTIFACTS" \
         --approval-timeout 600000 \
       | sed 's/^/   │    /'; then
    echo "   └─ 💥 web-ext sign failed; its output is above" >&2
    exit 1
  fi
  unset ISSUER SECRET

  signed="$(find "$ARTIFACTS" -maxdepth 1 -name '*.xpi' -print -quit)"
  [[ -n "$signed" ]] || { echo "   └─ 💥 web-ext reported success, yet left no .xpi in $ARTIFACTS" >&2; exit 1; }

  # one shipped version at a time: the prior packages leave with this one's arrival
  mkdir -p "$SIGNED_DIR" || exit 1
  find "$SIGNED_DIR" -maxdepth 1 -type f \( -name 'keyhop-*.xpi' -o -name 'keyhop-*.source.sha256' \) -delete
  cp "$signed" "$XPI" || { echo "   └─ 💥 could not write $XPI" >&2; exit 1; }
  printf '%s\n' "$SOURCE_SHA" >"$SHA_FILE"
  echo "   ├─ signed: ${XPI#"$GITROOT"/}"
fi

####################################################################
# pin — the policy installs exactly this package; a new filename per version
# makes the install_url change, so firefox installs the new package
####################################################################
tmp_policy="$(mktemp)" || exit 1
if jq --arg id "$ADDON_ID" --arg url "$INSTALL_URL" \
     '.policies.ExtensionSettings[$id] = { installation_mode: "force_installed", install_url: $url }' \
     "$POLICY" >"$tmp_policy" && mv "$tmp_policy" "$POLICY"; then
  echo "   ├─ pinned: policies.json → $INSTALL_URL"
else
  rm -f "$tmp_policy"
  echo "   └─ 💥 could not pin the policy entry in $POLICY" >&2
  exit 1
fi

echo "   └─ ✔ done. ship it to this box:"
echo "        rhx grove.provision --what 1.3.1.firefox --mode apply   # then fully quit + reopen firefox"

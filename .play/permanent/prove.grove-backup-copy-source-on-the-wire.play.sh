#!/usr/bin/env bash
######################################################################
# .what = the REAL aws cli's own request: the copy source each copy seam puts on the wire
#
# .why the cli url-encodes `--copy-source` itself. a seam that encodes it first sends
#   `grove%253D…`, a key no bucket has, and s3 answers NoSuchKey on every copy
#   (📜 2026-12-24, the hetzner grove: 342 snapshots not moved, on each pass). every other
#   play swaps the copy seam for a local dir, so none of them reads what the cli sends
#
# guarantee:
#   - no bucket is reached: the endpoint is a dead port on loopback, the credential a fake
#   - declines, exit 2, on a box with no aws cli
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "🌲 prove.grove-backup-copy-source-on-the-wire"

aws_real="$(type -P aws)" || { echo "   🌙 declines: this box has no aws cli, so no request can be read"; exit 2; }

# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/grove.backup.s3.versions.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

# an `aws` ahead on PATH: the real cli, aimed at a dead port, its debug kept
mkdir -p "$fixture/bin"
cat >"$fixture/bin/aws" <<EOF
#!/usr/bin/env bash
exec "$aws_real" "\$@" --debug --endpoint-url http://127.0.0.1:9 2>"$fixture/debug"
EOF
chmod +x "$fixture/bin/aws"
export PATH="$fixture/bin:$PATH"
export AWS_ACCESS_KEY_ID=fake AWS_SECRET_ACCESS_KEY=fake AWS_REGION=us-east-1 AWS_MAX_ATTEMPTS=1
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null AWS_EC2_METADATA_DISABLED=true
unset AWS_PROFILE AWS_SESSION_TOKEN

GROVE_BACKUP_BUCKET=bkt
GROVE_BACKUP_GROVE=grove-1

# the copy source as s3 reads it: the header the cli sent, url-decoded ONCE
source_sent() {
  local raw
  raw="$(grep -oE "x-amz-copy-source'?: b?'[^']+'" "$fixture/debug" | head -n 1 | sed -E "s/.*: b?'([^']+)'/\1/")"
  printf '%b' "${raw//%/\\x}"
}

key="grove=grove-1/user=camper/org=acme/repo=widget/tree=widget.feat-a+b/date=2026-12-02.tar.gz"
inside="grove=grove-1/bound=inside/${key#grove=grove-1/}"

echo "   the move into the bound"
grove_backup_s3_copy "$key" "$inside" >/dev/null 2>&1
claim "s3 reads the source key the move named" "$(source_sent)" "bkt/$key"

echo "   the recover of one version"
: >"$fixture/debug"
grove_backup_s3_version_current_set "$inside" "vid.1_A" >/dev/null 2>&1
claim "s3 reads the key and the version the recover named" "$(source_sent)" "bkt/$inside?versionId=vid.1_A"

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0

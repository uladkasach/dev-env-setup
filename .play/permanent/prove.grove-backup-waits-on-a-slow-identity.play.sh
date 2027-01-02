#!/usr/bin/env bash
######################################################################
# .what = the REAL aws cli, under the backup's one aws seam: an identity that takes two seconds to come is waited
#   for, and one that never comes still reads as no credential
#
# .why  = the cli gives a box's identity one try of one second. a grove's signer asks a remote service for it, so
#   one slow answer failed a whole pass (📜 four of a grove's passes over three days: `no aws credential`, 2s in)
#
# guarantee:
#   - no aws is reached: the identity is a stand-in on loopback, and the call it signs goes to a dead port
#   - declines, exit 2, on a box with no aws cli, or with no node
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
echo "🌲 prove.grove-backup-waits-on-a-slow-identity"
type -P aws >/dev/null || { echo "   🌙 declines: this box has no aws cli"; exit 2; }
type -P node >/dev/null || { echo "   🌙 declines: this box has no node, to stand in for the identity"; exit 2; }

# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  [[ "$2" == "$3" ]] && { echo "   • $1 ✔"; return; }
  echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2
  failed=1
}

fixture="$(mktemp -d)"
trap 'kill "$served" 2>/dev/null; rm -rf "$fixture"' EXIT

# the identity: each answer takes two seconds
cat >"$fixture/identity.js" <<'EOF'
const answers = (url) => {
  if (url === '/latest/api/token') return 'a-token';
  if (url.endsWith('/security-credentials/')) return 'a-role';
  return JSON.stringify({ Code: 'Success', Type: 'AWS-HMAC', AccessKeyId: 'fake', SecretAccessKey: 'fake', Token: 'fake',
    LastUpdated: '2026-01-01T00:00:00Z', Expiration: '2099-01-01T00:00:00Z' });
};
const server = require('http').createServer((ask, answer) => setTimeout(() => {
  answer.setHeader('x-aws-ec2-metadata-token-ttl-seconds', '21600');
  answer.end(answers(ask.url));
}, 2000));
server.listen(0, '127.0.0.1', () => console.log(server.address().port));
EOF
node "$fixture/identity.js" >"$fixture/port" &
served=$!
for _ in $(seq 50); do [[ -s "$fixture/port" ]] && break; sleep 0.1; done

unset AWS_PROFILE AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_EC2_METADATA_DISABLED
unset AWS_METADATA_SERVICE_TIMEOUT AWS_METADATA_SERVICE_NUM_ATTEMPTS
export AWS_REGION=us-east-1 AWS_MAX_ATTEMPTS=1 AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ENDPOINT_URL=http://127.0.0.1:9

AWS_EC2_METADATA_SERVICE_ENDPOINT="http://127.0.0.1:$(cat "$fixture/port")"
export AWS_EC2_METADATA_SERVICE_ENDPOINT
grove_backup_s3_whoami
claim "an identity two seconds away is waited for: the call is signed, and only the dead port stops it" "$?" 5
claim "and the cause is that port" "$(grep -c 'Could not connect to the endpoint URL' <<<"$GROVE_BACKUP_AWS_ERR")" 1

export AWS_EC2_METADATA_SERVICE_ENDPOINT=http://127.0.0.1:9
grove_backup_s3_whoami
claim "an identity that never comes is still told as no credential" "$?" 4

[[ "$failed" -ne 0 ]] && { echo "      │ $GROVE_BACKUP_AWS_ERR" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0

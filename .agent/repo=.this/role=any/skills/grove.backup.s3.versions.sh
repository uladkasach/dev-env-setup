#!/usr/bin/env bash
######################################################################
# .what = the version seams: every call the recover and the migrate make about one object's versions
#
# .why one home for the calls that read or write a VERSION, as `grove.backup.operations.sh` is the
#   home of the calls about a current object. each is its own function, so a play swaps it for a local dir.
#   it sits beside the skills, outside the bundle's pack-rules digest: an edit here repacks no tree
#
# usage: source it after grove.backup.sh (it calls grove_backup_aws and grove_backup_assert_in_bound)
######################################################################

# .what = every version and delete marker under a prefix → "key vid kind latest lastmod size class" per line
#   usage: grove_backup_s3_versions_get <prefix> <out>      rc as grove_backup_aws
grove_backup_s3_versions_get() {
  local prefix="$1" out="$2" raw rc
  raw="$(mktemp)" || return 1
  grove_backup_aws s3:ListBucketVersions "$raw" s3api list-object-versions \
    --bucket "$GROVE_BACKUP_BUCKET" --prefix "$prefix" --output json
  rc=$?
  [[ "$rc" -eq 0 ]] && {
    jq -r '(([(.Versions // [])[] | . + {kind: "version"}]) + ([(.DeleteMarkers // [])[] | . + {kind: "marker"}]))[]
      | select(.Key | test("[\u0001-\u001f\u007f-\u009f]") | not)
      | [.Key, .VersionId, .kind, (.IsLatest | @text), .LastModified, ((.Size // 0) | @text), (.StorageClass // "STANDARD")] | @tsv' \
      "$raw" >"$out" || rc=1
  }
  rm -f "$raw"
  return "$rc"
}

# .what = one version's facts → "sha256<TAB>class<TAB>restore" in <out>
grove_backup_s3_version_head_get() {
  local key="$1" vid="$2" out="$3"
  grove_backup_aws s3:GetObjectVersion "$out" s3api head-object \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" --version-id "$vid" \
    --query '[Metadata.sha256,StorageClass,Restore]' --output text
}

# .what = one version's `ttl` into <out>: empty where it carries none
grove_backup_s3_version_tag_get() {
  local key="$1" vid="$2" out="$3" raw rc
  raw="$(mktemp)" || return 1
  grove_backup_aws s3:GetObjectVersionTagging "$raw" s3api get-object-tagging \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" --version-id "$vid" \
    --query "TagSet[?Key=='ttl'].Value | [0]" --output text
  rc=$?
  [[ "$rc" -eq 0 ]] && sed 's/^None$//' "$raw" >"$out"
  rm -f "$raw"
  return "$rc"
}

# .what = set one version's `ttl`, by its version id; the key is checked to sit in this grove's bound first
grove_backup_s3_version_tag_set() {
  local key="$1" vid="$2" ttl="$3"
  grove_backup_assert_in_tag_scope "$key" || return
  grove_backup_aws s3:PutObjectVersionTagging /dev/null s3api put-object-tagging \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" --version-id "$vid" \
    --tagging "$(jq -cn --arg v "$ttl" '{TagSet: [{Key: "ttl", Value: $v}]}')"
}

# .what = copy one version back to its own key as the current one; its tags are replaced by none
# .why a copy's default directive is COPY, which carries the version's own `migrate` or `day` tag back
# ⚠️ the source goes in RAW, as in grove_backup_s3_copy: the cli encodes the key itself, and
#   leaves the `?versionId=` suffix as it is
grove_backup_s3_version_current_set() {
  local key="$1" vid="$2"
  grove_backup_assert_in_bound "$key" || return
  grove_backup_aws s3:CopyObject /dev/null s3api copy-object \
    --bucket "$GROVE_BACKUP_BUCKET" --copy-source "$GROVE_BACKUP_BUCKET/$key?versionId=$vid" --key "$key" \
    --metadata-directive COPY --tagging-directive REPLACE
}

# .what = ask s3 to thaw one archived version
grove_backup_s3_version_thaw() {
  local key="$1" vid="$2"
  grove_backup_aws s3:RestoreObject /dev/null s3api restore-object \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" --version-id "$vid" \
    --restore-request '{"Days":7,"GlacierJobParameters":{"Tier":"Standard"}}'
}

#!/usr/bin/env bash
######################################################################
# .what = the ssh daemon's capacity: sessions per connection, and the
#         unauthenticated connections it admits at once
#
# .why it is a bundle apart from 2.3.ssh
#   - 2.3.ssh puts the ssh halves on the box and gives the box a keypair
#   - this one points the daemon at this repo's capacity config
#   - an apt miss and a refused config are repaired by different acts
#
# .why only `cloud@*`
#   - a cloud grove is reached over ssh, so its daemon carries every crew's duct
#   - a local grove has no ssh server, by invariant: inbound is dropped
#     (define.invariant.local-grove-is-outbound-only), 2.3.ssh installs the
#     server package on `cloud@*` alone and masks the unit elsewhere. so a local
#     grove has no `sshd` to test a candidate with and no daemon to load it
#
# .why one drop-in of our own, never an edit of infra's
#   - infra writes 00-grove.conf (hetzner) / 99-grove.conf (ec2): AllowUsers and auth
#   - two writers on one file is the defect (rule.forbid.two-writers-on-one-artifact)
#   - disjoint keywords keep the two files sound; the verify scans for overlap
#
# .why it dispatches after 2.3.ssh
#   - sshd must be on the box before its config can be tested with `sshd -t`
#
# .the overrides serve a play (prove.sshd-capacity-refuses-a-bad-candidate), never a box
#   - GROVE_SSHD_DIR (default /etc/ssh) · GROVE_SSHD_BIN (default /usr/sbin/sshd)
######################################################################

grove_provision_2_10_sshd() {
  bundle.upgrade 2.10.sshd.configure.upsert
  bundle.upgrade 2.10.sshd.configure.verify
}

# .what = set the caller's declared locals from `name=value` args
# .why  = every operation in this bundle takes named inputs (rule.forbid.positional-args);
#         one parse lets each operation declare its inputs in one line
# .note = bash scopes locals dynamically, so the caller's `local x=""` is the variable
#         `printf -v x` writes. a name the caller never declared is refused, loud
grove_provision_2_10_sshd_args() {
  local __pair __name
  for __pair in "$@"; do
    __name="${__pair%%=*}"
    if ! [[ "$__pair" == *=* && "$__name" =~ ^[a-z_]+$ && -v "$__name" ]]; then
      echo "   💥 MalfunctionError: ${FUNCNAME[1]} takes no input '$__name'" >&2
      return 1
    fi
    printf -v "$__name" '%s' "${__pair#*=}"
  done
}

# .what = the value one keyword takes in sshd config text: the first line whose
#         keyword matches, case-blind
# .why  = the asset, a live drop-in, and `sshd -T` output all speak `keyword value` lines
grove_provision_2_10_sshd_as_keyword_value() {
  local text="" key=""
  grove_provision_2_10_sshd_args "$@" || return 1
  awk -v key="$key" 'tolower($1) == tolower(key) { print $2; exit }' <<< "$text"
}

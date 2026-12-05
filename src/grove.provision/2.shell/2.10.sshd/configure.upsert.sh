#!/usr/bin/env bash
######################################################################
# .what = put this repo's capacity drop-in under /etc/ssh/sshd_config.d, and have
#         the live daemon load it
#
# 🛑 .the order is load-bear: test, then place, then reload
#   1. the candidate is tested by `sshd -t` BEFORE it reaches the live dir
#      - a refused file in sshd_config.d is read by the next connection's sshd
#      - ⇒ one bad file there is a grove no duct can reach, on a box with no console
#   2. it is placed by a rename in the same dir, so no reader sees half a file
#   3. `sshd -t` runs again on the whole live config, then `systemctl reload ssh`
#      - reload, never restart: a restart drops the listener, and every duct with it
#
# 🛑 .a failed live test or reload RESTORES the prior file, then fails loud
#   - `sshd -T` reads files, never the live daemon
#   - ⇒ a file the daemon never loaded would read 32 forever while the box runs 10
#   - and the next apply would find the file current, and skip the reload
#   - ⇒ the file on disk must always be the config the daemon runs
#   - a rollback that itself fails says so, as a 💥 with the hand fix; never "rolled back"
#
# .why the file name `00-grove-capacity.conf`
#   - sshd takes the FIRST value it reads for a keyword; drop-ins load in name order
#   - `00-grove-capacity` sorts ahead of infra's `00-grove.conf` and `99-grove.conf`
#   - ⇒ ours is read first, so it beats every top-level line in a later file
#   - ⚠️ a `Match` block in a later file still overrides ours for its user, so
#     the verify reads the effective value per seat (prove.sshd-capacity-refuses-a-bad-candidate)
#
# .why open connections keep their old cap
#   - a reload changes the config for NEW connections only
#   - the verify counts the old ones on every run, and names the close
#
# guarantee:
#   - idempotent: a current file means no write and no reload
#   - every call that leaves the process is bounded by `timeout` and fed </dev/null
#   - writes only /etc/ssh/sshd_config.d/00-grove-capacity.conf; never infra's files
######################################################################

grove_provision_2_10_sshd_configure_upsert() {
  local asset="$GROVE_SRC/grove.provision/2.shell/2.10.sshd/00-grove-capacity.conf"
  local sshd_dir="${GROVE_SSHD_DIR:-/etc/ssh}"
  local live="$sshd_dir/sshd_config.d/00-grove-capacity.conf"
  local sshd_bin="${GROVE_SSHD_BIN:-/usr/sbin/sshd}"

  ####################################################################
  # 0. a daemon to tune? only a cloud grove has one (see _.sh)
  ####################################################################
  if [[ "$GROVE_ENV_SERVER" != cloud@* ]]; then
    echo "   🌙 declined — a $GROVE_ENV_SERVER grove has no ssh server (2.3.ssh), so no daemon is here to tune"
    return 0
  fi

  if [[ ! -f "$asset" ]]; then
    echo "   💥 MalfunctionError: the capacity asset is absent from this checkout" >&2
    echo "      ⇒ expected: $asset" >&2
    echo "      fix: push the whole checkout to this box, then re-run the apply" >&2
    return 1
  fi

  ####################################################################
  # 1. already current? then no write and no reload — a read any seat may do
  ####################################################################
  if [[ -f "$live" ]] && cmp -s "$asset" "$live"; then
    echo "   • $live current — no write, no reload"
    return 0
  fi

  local observed="absent"
  [[ -f "$live" ]] && observed="drifted from this repo"
  bundle.root.owns "the sshd capacity drop-in" "$live: $observed" || return 0

  if [[ ! -x "$sshd_bin" ]]; then
    echo "   ✋ ConstraintError: $sshd_bin is absent, so no candidate can be tested" >&2
    echo "      fix: rhx grove.provision --what 2.3.ssh --mode apply" >&2
    return 2
  fi

  # the temp dir is removed on every exit path, so the write lives in its own function
  local probe_dir rc=0
  probe_dir="$(mktemp -d)" || { echo "   💥 MalfunctionError: mktemp failed" >&2; return 1; }
  grove_provision_2_10_sshd_write asset="$asset" sshd_dir="$sshd_dir" live="$live" \
    sshd_bin="$sshd_bin" probe_dir="$probe_dir" || rc=$?
  rm -rf "$probe_dir"
  return "$rc"
}

# .what = test, place, and load the candidate (steps 1-3 of the header)
# .why  = the order is the safety; each step is a named leaf, so this reads as the order
grove_provision_2_10_sshd_write() {
  local asset="" sshd_dir="" live="" sshd_bin="" probe_dir=""
  grove_provision_2_10_sshd_args "$@" || return 1
  local prior="$probe_dir/prior.conf"

  grove_provision_2_10_sshd_candidate_test asset="$asset" sshd_dir="$sshd_dir" sshd_bin="$sshd_bin" probe_dir="$probe_dir" || return $?
  grove_provision_2_10_sshd_prior_keep live="$live" prior="$prior" || return $?
  grove_provision_2_10_sshd_candidate_place asset="$asset" live="$live" || return $?
  grove_provision_2_10_sshd_live_test sshd_dir="$sshd_dir" sshd_bin="$sshd_bin" live="$live" prior="$prior" || return $?
  grove_provision_2_10_sshd_reload asset="$asset" live="$live" prior="$prior"
}

# .what = `sshd -t` on the candidate read ahead of the whole live config
# .why  = it reproduces what sshd reads once ours sorts first, before any file moves;
#         a duplicate key from the prior copy of ours is harmless: first value wins
grove_provision_2_10_sshd_candidate_test() {
  local asset="" sshd_dir="" sshd_bin="" probe_dir="" said
  grove_provision_2_10_sshd_args "$@" || return 1
  local probe="$probe_dir/sshd_config.probe"

  grove_provision_2_10_sshd_as_probe_config asset="$asset" sshd_dir="$sshd_dir" > "$probe" \
    || { echo "   💥 MalfunctionError: could not write the probe config at $probe" >&2; return 1; }

  if ! said="$(timeout -k 5 30 sudo -n "$sshd_bin" -t -f "$probe" </dev/null 2>&1)"; then
    echo "   ✋ ConstraintError: sshd refused the candidate; the live config is untouched" >&2
    bundle.said "      " "$said" >&2
    echo "      ⇒ no file moved, and no reload ran — every duct is as it was" >&2
    echo "      fix: correct $asset in this repo, then re-run the apply" >&2
    return 2
  fi
  echo "   • candidate passes sshd -t ✔"
}

# .what = the probe config text: the candidate, then an Include of the live config
# .why  = sshd reads the candidate first, exactly as it will once ours sorts first
grove_provision_2_10_sshd_as_probe_config() {
  local asset="" sshd_dir=""
  grove_provision_2_10_sshd_args "$@" || return 1
  cat "$asset" || return 1
  echo "Include $sshd_dir/sshd_config"
}

# .what = copy the live drop-in aside, if there is one, so a rollback can restore it
# .why  = a failed copy must stop the write: a rollback with no copy would delete
#         the prior file rather than restore it
grove_provision_2_10_sshd_prior_keep() {
  local live="" prior="" said
  grove_provision_2_10_sshd_args "$@" || return 1
  [[ -f "$live" ]] || return 0

  if ! said="$(cp -p "$live" "$prior" 2>&1)"; then
    echo "   💥 MalfunctionError: could not copy the prior $live aside; no file was moved" >&2
    bundle.said "      " "$said" >&2
    echo "      fix: free space under ${TMPDIR:-/tmp}, then re-run the apply" >&2
    return 1
  fi
}

# .what = place the candidate by a rename in the live dir
# .why  = the temp name has no `.conf` suffix, and the Include reads `*.conf`, so a
#         half-written temp is never read
grove_provision_2_10_sshd_candidate_place() {
  local asset="" live="" said
  grove_provision_2_10_sshd_args "$@" || return 1
  local temp="${live%/*}/.00-grove-capacity.conf.candidate"

  if ! said="$(timeout -k 5 30 sudo -n install -m 0644 -o root -g root "$asset" "$temp" </dev/null 2>&1)" \
    || ! said="$(timeout -k 5 30 sudo -n mv -f "$temp" "$live" </dev/null 2>&1)"; then
    echo "   💥 MalfunctionError: could not place $live" >&2
    bundle.said "      " "$said" >&2
    timeout -k 5 30 sudo -n rm -f "$temp" </dev/null
    echo "      ⇒ the live drop-in is as it was; the daemon was not reloaded" >&2
    echo "      fix: read the words above (a full disk or a lost sudo grant are the usual causes)," >&2
    echo "        then re-run the apply" >&2
    return 1
  fi
  echo "   • $live placed (0644 root)"
}

# .what = `sshd -t` on the whole live config, with ours placed
# .why  = a foreign file can refuse once ours is in; then ours rolls back
grove_provision_2_10_sshd_live_test() {
  local sshd_dir="" sshd_bin="" live="" prior="" said
  grove_provision_2_10_sshd_args "$@" || return 1

  said="$(timeout -k 5 30 sudo -n "$sshd_bin" -t -f "$sshd_dir/sshd_config" </dev/null 2>&1)" && return 0

  echo "   ✋ ConstraintError: the live config refused once ours was placed" >&2
  bundle.said "      " "$said" >&2
  grove_provision_2_10_sshd_rollback live="$live" prior="$prior" || return 1
  echo "      fix: read the refusal above; a file in sshd_config.d other than ours is the usual cause" >&2
  return 2
}

# .what = have the live daemon load the placed file; a failed reload rolls ours back
# .why  = active → reload · inactive → its next start reads the file, so no reload is
#         owed · any other answer (failed, no answer) is a daemon this run cannot vouch for
grove_provision_2_10_sshd_reload() {
  local asset="" live="" prior="" said status
  grove_provision_2_10_sshd_args "$@" || return 1
  status="$(timeout -k 5 10 systemctl is-active ssh.service </dev/null)"

  if [[ "$status" == "inactive" ]]; then
    echo "   • ssh.service inactive — its next start loads the new caps"
    return 0
  fi

  if [[ "$status" != "active" ]]; then
    echo "   💥 MalfunctionError: ssh.service answers '${status:-<no answer>}', so no reload was sent" >&2
    echo "      ⇒ $live passes sshd -t and stays; the daemon's next start loads it" >&2
    echo "      read why:  journalctl -u ssh.service -n 40" >&2
    return 1
  fi

  if ! said="$(timeout -k 5 30 sudo -n systemctl reload ssh.service </dev/null 2>&1)"; then
    echo "   💥 MalfunctionError: systemctl reload ssh failed" >&2
    bundle.said "      " "$said" >&2
    grove_provision_2_10_sshd_rollback live="$live" prior="$prior" || return 1
    echo "      ⇒ the daemon runs its prior config, and the file on disk again says so" >&2
    echo "      read why:  journalctl -u ssh.service -n 40" >&2
    return 1
  fi

  local sessions
  sessions="$(grove_provision_2_10_sshd_as_keyword_value text="$(<"$asset")" key=maxsessions)"
  echo "   • ssh.service reloaded — new connections take MaxSessions $sessions ✔"
  echo "      ⇒ open connections keep their old cap until they close; the verify counts them"
}

# .what = put the prior drop-in back, or remove ours if there was none; say which
# .why  = the file on disk must match the config the daemon runs (see the header).
#         a rollback that fails leaves a file the daemon never loaded, so it is a 💥
#         with the hand fix, never a quiet "rolled back"
grove_provision_2_10_sshd_rollback() {
  local live="" prior="" said
  grove_provision_2_10_sshd_args "$@" || return 1

  if [[ -f "$prior" ]] && said="$(timeout -k 5 30 sudo -n install -m 0644 -o root -g root "$prior" "$live" </dev/null 2>&1)"; then
    echo "      ⇒ the prior $live was restored" >&2
    return 0
  fi
  if [[ ! -f "$prior" ]] && said="$(timeout -k 5 30 sudo -n rm -f "$live" </dev/null 2>&1)"; then
    echo "      ⇒ ours was removed; $live is absent, as before" >&2
    return 0
  fi

  echo "   💥 MalfunctionError: the rollback failed too; $live is ours, and the daemon never loaded it" >&2
  bundle.said "      " "$said" >&2
  echo "      ⇒ an apply now would find it current and skip the reload" >&2
  echo "      fix: on the ground seat, remove it by hand, then re-run the apply —" >&2
  echo "        sudo rm -f $live" >&2
  return 1
}

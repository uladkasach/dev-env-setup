#!/usr/bin/env bash
######################################################################
# .what = prove this grove's sshd takes the caps this repo declares
#
# .the claims, each with its own fix
#   1. our drop-in exists and matches this repo                      (any seat)
#   2. the box runs the declared values, for each seat               (needs `sshd -T`)
#   3. no other file declares either key                             (any seat)
#   4. no connection predates the caps                               (any seat; warn only)
#
# 🛑 .why claim 2 reads the EFFECTIVE value, never our file alone
#   - sshd takes the FIRST value it reads for a keyword
#   - a line above the `Include` in sshd_config, or a file that sorts ahead of
#     ours, wins over a correct drop-in; a `Match` block in a later file wins for its user
#   - `sshd -T -C user=…` prints what sshd would apply to that seat's connection
#
# 🛑 .why claim 2 has three answers, never two
#   - read → judge the values · refused → ✋, sshd's own words shown: a config sshd
#     rejects is the defect this claim exists for · unread → 🌙, only where this seat
#     has no root AND sshd's words name a host key, the one read root alone may make
#
# ⚠️ .why the verify never claims WHICH file won
#   - `sshd -T` prints values, never their sources
#   - to name the winner would re-derive sshd's precedence here: a second parser
#   - ⇒ claim 3 lists every declarer with its line, and lets the reader see
#
# ⚠️ .why a dead second declarer is a ⚠️, never a ✋
#   - while the box runs ours, a later line does no harm today
#   - a ✋ there fails every healthy grove, and a check that cries wolf gets silenced
#   - a rename that reorders the files would flip the box with no other signal,
#     so it is named, with its owner
#
# ⚠️ .why old connections are a ⚠️ on every run, never once
#   - a reload changes the config for new connections only
#   - an old master keeps the old cap until its client closes it
#   - the close lives on the client, outside this repo, so the box can only say it
#
# .why a fix-text names the path form of the driver
#   - a grove's `rhx` resolves no repo skill (rule.forbid.the-driver-by-path, carve-out 3),
#     so a fix this verify hands to a grove seat calls the driver by its path
#
# guarantee:
#   - READ-ONLY. `sudo -n` is used only to read, and only where it needs no password
#   - every call that leaves the process is bounded by `timeout` and fed </dev/null
#
# exit:
#   0 = every claim passes (a ⚠️ does not fail)
#   1 = a claim failed, and which is named (the repo's verify convention)
######################################################################

grove_provision_2_10_sshd_configure_verify() {
  local asset="$GROVE_SRC/grove.provision/2.shell/2.10.sshd/00-grove-capacity.conf"
  local sshd_dir="${GROVE_SSHD_DIR:-/etc/ssh}"
  local live="$sshd_dir/sshd_config.d/00-grove-capacity.conf"
  local sshd_bin="${GROVE_SSHD_BIN:-/usr/sbin/sshd}"
  local failed=0

  if [[ "$GROVE_ENV_SERVER" != cloud@* ]]; then
    echo "   🌙 declined — a $GROVE_ENV_SERVER grove has no ssh server (2.3.ssh), so no caps are claimed"
    return 0
  fi

  if [[ ! -f "$asset" ]]; then
    echo "   💥 MalfunctionError: the capacity asset is absent from this checkout" >&2
    echo "      ⇒ expected: $asset; with no declared values there is no claim to judge" >&2
    echo "      fix: push the whole checkout to this box, then re-run" >&2
    return 1
  fi

  local want_sessions want_startups fix_apply
  want_sessions="$(grove_provision_2_10_sshd_as_keyword_value text="$(<"$asset")" key=maxsessions)"
  want_startups="$(grove_provision_2_10_sshd_as_keyword_value text="$(<"$asset")" key=maxstartups)"
  fix_apply="$(grove_provision_2_10_sshd_as_fix_apply)"

  ####################################################################
  # 1. our drop-in exists and matches this repo
  ####################################################################
  grove_provision_2_10_sshd_ours_current asset="$asset" live="$live" want_sessions="$want_sessions" \
    want_startups="$want_startups" fix_apply="$fix_apply" || failed=$(( failed + 1 ))

  ####################################################################
  # 2. the box runs the declared values, for each seat
  #    effective = 1 read and matched · 0 a mismatch · -1 unread · -2 sshd refused the config
  ####################################################################
  local effective=1 seat said rc
  for seat in ground camper; do
    said="$(grove_provision_2_10_sshd_effective sshd_bin="$sshd_bin" sshd_dir="$sshd_dir" seat="$seat")" && rc=0 || rc=$?

    if [[ "$rc" -eq 2 ]]; then
      echo "   🌙 effective caps for '$seat' unread — this seat has no root, and sshd -T needs the host keys"
      bundle.said "      " "$said"
      echo "      ⇒ the ground seat's verify reads them; claims 1, 3, and 4 still run here"
      effective=-1
      break
    fi

    if [[ "$rc" -ne 0 ]]; then
      echo "   ✋ ConstraintError: sshd -T refused this box's config for '$seat'" >&2
      bundle.said "      " "$said" >&2
      echo "      ⇒ a config sshd refuses is read by the next connection's sshd; no duct can open" >&2
      echo "      fix: correct the file sshd names above, at its owner" >&2
      effective=-2
      failed=$(( failed + 1 ))
      break
    fi

    grove_provision_2_10_sshd_seat_matches said="$said" seat="$seat" \
      want_sessions="$want_sessions" want_startups="$want_startups" && continue
    effective=0
    failed=$(( failed + 1 ))
  done

  ####################################################################
  # 3. every file that declares either key, with its line
  ####################################################################
  grove_provision_2_10_sshd_declarers_report sshd_dir="$sshd_dir" live="$live" \
    effective="$effective" fix_apply="$fix_apply"

  ####################################################################
  # 4. connections born before the caps keep the old cap (warn only)
  ####################################################################
  [[ -f "$live" ]] && grove_provision_2_10_sshd_old_connections live="$live"

  [[ "$failed" -eq 0 ]] || return 1
}

# .what = the apply, as a fix-text: the routine one-bundle apply to a grove, from the laptop
# .why  = the write needs ground's root, and the change reaches a grove by a push and
#         a send (rule.forbid.the-driver-by-path, carve-out 3) — the same on every seat
grove_provision_2_10_sshd_as_fix_apply() {
  local grove; grove="$(hostname)"
  echo "from the laptop, push the checkout, then apply on the ground seat —
        rhx git.grove.push ${grove:-<grove>}.ground --from . --into git/more/dev-env-setup --mode apply
        rhx git.grove.send ${grove:-<grove>}.ground --reply --within 900 \\
          --what 'bash \$HOME/git/more/dev-env-setup/src/grove.provision._.sh --what 2.10.sshd --mode apply'"
}

# .what = claim 1: our drop-in exists and matches this repo
# .why  = its own operation, so each outcome is an early return
grove_provision_2_10_sshd_ours_current() {
  local asset="" live="" want_sessions="" want_startups="" fix_apply=""
  grove_provision_2_10_sshd_args "$@" || return 1

  if [[ ! -f "$live" ]]; then
    echo "   ✋ ConstraintError: this grove has no capacity drop-in ($live)" >&2
    echo "      ⇒ no file this repo writes declares MaxSessions; the box runs the" >&2
    echo "        compiled default of 10 unless another file sets it (see below)" >&2
    echo "      fix: $fix_apply" >&2
    return 1
  fi

  if ! cmp -s "$asset" "$live"; then
    local have; have="$(grove_provision_2_10_sshd_as_keyword_value text="$(<"$live")" key=maxsessions)"
    echo "   ✋ ConstraintError: this grove's drop-in declares MaxSessions ${have:-<none>}; this repo declares $want_sessions" >&2
    echo "      ⇒ $live differs from this repo's copy" >&2
    echo "      fix: $fix_apply" >&2
    return 1
  fi

  echo "   • $live declares MaxSessions $want_sessions, MaxStartups $want_startups — current ✔"
}

# .what = `sshd -T` for one seat's connection: its config dump, or why it could not
# .why  = three answers, by exit: 0 the dump · 1 sshd refused the config · 2 unread
#         (no root on this seat, and sshd's words name a host key). sshd's words are
#         the output on 1 and 2, so the caller can show them
grove_provision_2_10_sshd_effective() {
  local sshd_bin="" sshd_dir="" seat="" said
  grove_provision_2_10_sshd_args "$@" || return 1
  local config="$sshd_dir/sshd_config" spec="user=$seat,host=localhost,addr=127.0.0.1"

  said="$(timeout -k 5 15 "$sshd_bin" -T -f "$config" -C "$spec" </dev/null 2>&1)" && { printf '%s\n' "$said"; return 0; }

  # root may read what this seat could not: its answer is the verdict
  if timeout -k 5 10 sudo -n true </dev/null 2>/dev/null; then
    said="$(timeout -k 5 15 sudo -n "$sshd_bin" -T -f "$config" -C "$spec" </dev/null 2>&1)" && { printf '%s\n' "$said"; return 0; }
    printf '%s\n' "$said"
    return 1
  fi

  printf '%s\n' "$said"
  grove_provision_2_10_sshd_is_host_key_refusal said="$said" && return 2
  return 1
}

# .what = does sshd's refusal name a host key — the one file root alone may read?
grove_provision_2_10_sshd_is_host_key_refusal() {
  local said=""
  grove_provision_2_10_sshd_args "$@" || return 1
  [[ "${said,,}" == *"host key"* || "${said,,}" == *"hostkey"* ]]
}

# .what = judge one seat's effective caps against the declared values; say the verdict
grove_provision_2_10_sshd_seat_matches() {
  local said="" seat="" want_sessions="" want_startups="" sessions startups
  grove_provision_2_10_sshd_args "$@" || return 1
  sessions="$(grove_provision_2_10_sshd_as_keyword_value text="$said" key=maxsessions)"
  startups="$(grove_provision_2_10_sshd_as_keyword_value text="$said" key=maxstartups)"

  if [[ "$sessions" == "$want_sessions" ]] && [[ "$startups" == "$want_startups" ]]; then
    echo "   • sshd runs maxsessions $sessions, maxstartups $startups for '$seat' ✔"
    return 0
  fi
  echo "   ✋ ConstraintError: sshd runs maxsessions ${sessions:-?}, maxstartups ${startups:-?} for '$seat';" >&2
  echo "      this repo declares $want_sessions and $want_startups" >&2
  return 1
}

# .what = claim 3: every file that declares either key, with its line
# .why  = the report's shape follows claim 2's verdict ($effective: 1 ok, 0 mismatch,
#         -1 unread, -2 refused); it fails no run itself — claim 2 already counted any failure
grove_provision_2_10_sshd_declarers_report() {
  local sshd_dir="" live="" effective="" fix_apply="" declarers foreign
  grove_provision_2_10_sshd_args "$@" || return 1

  if ! declarers="$(grove_provision_2_10_sshd_declarers sshd_dir="$sshd_dir")"; then
    echo "   ⚠️ claim 3 unread — a file under $sshd_dir could not be read"
    bundle.said "      " "$declarers"
    echo "      ⇒ claim 2's effective read is the guard; this list only names who declares"
    return 0
  fi
  foreign="$(grove_provision_2_10_sshd_get_foreign_declarers declarers="$declarers" live="$live")"

  # a failed claim 2: list every declarer, ours tagged, and name where the fix lives
  if [[ "$effective" -eq 0 ]]; then
    echo "      ⇒ files that declare MaxSessions or MaxStartups:" >&2
    [[ -z "$declarers" ]] && echo "        none — the box runs the compiled default" >&2
    [[ -n "$declarers" ]] && grove_provision_2_10_sshd_as_tagged_declarers declarers="$declarers" live="$live" >&2
    echo "      ⇒ sshd takes the first value it reads; this repo writes only its own drop-in" >&2
    if [[ -z "$foreign" ]]; then
      echo "      fix: $fix_apply" >&2
      return 0
    fi
    echo "      fix: remove the other line at its owner; this repo never edits a file it does not own" >&2
    echo "        ⇒ a line in sshd_config: a hand edit is the usual cause" >&2
    echo "        ⇒ a line in infra's drop-in: $(grove_provision_2_10_sshd_infra_owner)" >&2
    return 0
  fi

  # no other declarer: the clean case
  if [[ -z "$foreign" ]]; then
    echo "   • no other file declares MaxSessions or MaxStartups ✔"
    return 0
  fi

  # another declarer, and this seat cannot read which value wins
  if [[ "$effective" -eq -1 ]]; then
    echo "   ⚠️ another file declares a cap; this seat cannot read which value the box runs"
    grove_provision_2_10_sshd_as_bullets text="$foreign"
    echo "      ⇒ the ground seat's verify reads the effective value and judges it"
    return 0
  fi

  # another declarer, and sshd refused the config, so no value runs to judge
  if [[ "$effective" -eq -2 ]]; then
    echo "   ⚠️ another file declares a cap; judge it once sshd accepts the config"
    grove_provision_2_10_sshd_as_bullets text="$foreign"
    return 0
  fi

  # another declarer, dead while ours is read first
  echo "   ⚠️ another file declares a cap; the box runs this repo's value today"
  grove_provision_2_10_sshd_as_bullets text="$foreign"
  echo "      ⇒ the other line is dead while ours is read first; a rename that"
  echo "        reorders the files would flip the box with no other signal"
  echo "      fix: remove it at its owner — infra's drop-in: $(grove_provision_2_10_sshd_infra_owner)"
}

# .what = the repo and file that write infra's sshd drop-in on this platform
# .why  = a fix names the place to edit, never only the team that owns it
grove_provision_2_10_sshd_infra_owner() {
  case "${GROVE_ENV_SERVER#*@}" in
    hetzner.*) echo "ahbode/infrastructure, provision/hetzner.infra/grove/genHetznerGroveBootstrapShell.ts" ;;
    aws.ec2) echo "ahbode/infrastructure, provision/aws.infra/account=camp/grove/genGroveHibernatorUserData.ts" ;;
    *) echo "ahbode/infrastructure, the grove bootstrap for ${GROVE_ENV_SERVER#*@}" ;;
  esac
}

# .what = every `path:line   text` that declares MaxSessions or MaxStartups
# .why  = files are 0644, so any seat can read them; no precedence is derived here.
#         grep exits 1 on no match (a clean list) and 2 on a read fault (returned, with its words)
grove_provision_2_10_sshd_declarers() {
  local sshd_dir="" said rc f
  grove_provision_2_10_sshd_args "$@" || return 1
  local files=("$sshd_dir/sshd_config")
  for f in "$sshd_dir"/sshd_config.d/*.conf; do [[ -f "$f" ]] && files+=("$f"); done

  said="$(grep -n -i -H -E '^[[:space:]]*(MaxSessions|MaxStartups)[[:space:]]' "${files[@]}" 2>&1)" && rc=0 || rc=$?
  [[ "$rc" -le 1 ]] || { printf '%s\n' "$said"; return 1; }
  [[ -n "$said" && "$rc" -eq 0 ]] && sed -E 's/^([^:]+):([0-9]+):[[:space:]]*/\1:\2   /' <<< "$said"
  return 0
}

# .what = the declarer lines that are not this repo's drop-in
grove_provision_2_10_sshd_get_foreign_declarers() {
  local declarers="" live=""
  grove_provision_2_10_sshd_args "$@" || return 1
  awk -v live="$live:" 'NF && index($0, live) != 1' <<< "$declarers"
}

# .what = the declarer lines, indented, with this repo's drop-in tagged
grove_provision_2_10_sshd_as_tagged_declarers() {
  local declarers="" live=""
  grove_provision_2_10_sshd_args "$@" || return 1
  awk -v live="$live:" '{ tag = (index($0, live) == 1) ? "   (this repo)" : ""; print "        " $0 tag }' <<< "$declarers"
}

# .what = each line of text as a `⇒` bullet under a verdict
grove_provision_2_10_sshd_as_bullets() {
  local text=""
  grove_provision_2_10_sshd_args "$@" || return 1
  awk '{ print "      ⇒ " $0 }' <<< "$text"
}

# .what = claim 4: count the ssh connections born before our drop-in last changed; warn if any
# .why  = `ps` shows every process's age to any seat; one `[priv]` monitor per connection.
#         a read that fails is a ⚠️ that says so, never a quiet ✔
grove_provision_2_10_sshd_old_connections() {
  local live="" mtime listed count
  grove_provision_2_10_sshd_args "$@" || return 1

  if ! mtime="$(stat -c '%Y' "$live" 2>&1)"; then
    echo "   ⚠️ claim 4 unread — stat could not read $live, so old connections are uncounted"
    bundle.said "      " "$mtime"
    return 0
  fi
  if ! listed="$(timeout -k 5 10 ps -eo etimes=,args= </dev/null 2>&1)"; then
    echo "   ⚠️ claim 4 unread — ps failed, so old connections are uncounted"
    bundle.said "      " "$listed"
    return 0
  fi
  count="$(grove_provision_2_10_sshd_get_old_connection_count listed="$listed" age="$(( $(date +%s) - mtime ))")"

  if [[ "$count" -eq 0 ]]; then
    echo "   • no ssh connection predates the cap change ✔"
    return 0
  fi

  echo "   ⚠️ $count ssh connection(s) predate the cap change, and keep the old cap"
  echo "      ⇒ a reload applies to new connections only; an old master refuses"
  echo "        any session past its old cap until it closes"
  echo "      fix: close each old master from its client (ssh -O exit <host>), or let it"
  echo "        close on its own; the next connection takes the new cap"
}

# .what = how many `ps -eo etimes=,args=` lines are an ssh connection older than `age` seconds
# .why  = each connection has one `sshd: <user> [priv]` monitor (`sshd-session` on newer
#         openssh); the listener and the per-session children carry no `[priv]`
grove_provision_2_10_sshd_get_old_connection_count() {
  local listed="" age=""
  grove_provision_2_10_sshd_args "$@" || return 1
  awk -v age="$age" '/sshd(-session)?: .*\[priv\]/ && $1 > age { n++ } END { print n + 0 }' <<< "$listed"
}

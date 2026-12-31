#!/usr/bin/env bash
######################################################################
# .what = the open-hours gate — a reconciler, its systemd user unit, and a
#         timer that re-asks the policy twice an hour
#
# .why
#   - inside the declared window the global commit and radio gates are closed
#   - it is opt-in per box: the marker at `GROVE_OPENHOURS_OPTIN` is the switch
#   - every box runs every phase, and an absent marker tears the gate down
#   - the reconciler stands in a linked dir this bundle builds
#   - every argument: `howdoes.the-openhours-gate-converges` · the recipe: `howto.opt-into-openhours`
#
# usage:
#   rhx grove.provision --what 5.18.openhours --mode apply
######################################################################

# .what = the opt-in marker, this seat's election and the whole switch
# .why under `~/.config`, and PRESENCE is the contract: `howdoes.the-openhours-gate-converges`
GROVE_OPENHOURS_OPTIN="${XDG_CONFIG_HOME:-$HOME/.config}/grove/openhours.optin"

# .what = has THIS box elected the gate?  `in` | `out`
# .why  = ONE reader, and it never writes: a write would grant the opt-in it asks about
grove_provision_5_18_openhours_optin_state() {
  [[ -f "$GROVE_OPENHOURS_OPTIN" ]] && { echo in; return 0; }
  echo out
}

# .what = the cwd the reconciler stands in, a baked path off `$HOME`, declared once
GROVE_OPENHOURS_CWD="$HOME/.local/state/machine_openhours/cwd"

# .what = the schedule, declared once in the tree for every box
# ⚠️ the days are a contiguous range, so `mon,tue,thu` is inexpressible
GROVE_OPENHOURS_DAYS="1-5"             # iso weekdays, mon=1 .. sun=7, contiguous
GROVE_OPENHOURS_FROM="08:00"           # inclusive
GROVE_OPENHOURS_TILL="20:00"           # exclusive
GROVE_OPENHOURS_ZONE="America/Chicago"

# .what = the days the human is AROUND inside the window — able to answer on short notice
# .why  = the window is when robots work but never ship: the human cannot be reached fast,
#         so a defect would sit. a weekday off lifts that, for the span registered here
# shape: one entry per line, each registered by hand for that one day
#   "2026-11-27"              → the full day
#   "2026-11-27 13:00-20:00"  → those hours alone; the span must touch FROM or TILL,
#                               so the time a human vouches for joins the time already open
# 🛑 never a holiday calendar. the holiday itself is family time and stays gated; a day
#    off beside it is the usual entry. a day nobody registers stays under the window
# ⚠️ a past date matches no day, so a stale entry can never open the gate again
GROVE_OPENHOURS_AROUND=(
  "2026-11-27"   # full day around
  "2026-12-24"   # full day around
  "2026-12-25"   # full day around
  "2026-12-28"   # full day around
  "2026-12-29"   # full day around
  "2026-12-30"   # full day around
  "2026-12-31"   # full day around
  "2027-01-01"   # full day around
  "2027-01-02"   # full day around
  "2027-01-03"   # full day around
)

# the rendered copy the PAYLOAD reads. it runs from `~/.local/bin`, outside any
# checkout, so it cannot source this file — see the render below
GROVE_OPENHOURS_SCHEDULE="$HOME/.local/state/machine_openhours/schedule.env"

# .what = is the declared schedule well formed? stdout names the first fault
# .why  = ONE reader, so the upsert and the verify cannot cut the set two ways
# 🛑 the zone is read off `/usr/share/zoneinfo`, never via `date`, which answers a typo in utc
# ⚠️ `10#` on the times: bash reads `0800` as OCTAL
grove_provision_5_18_openhours_schedule_check() {
  local lo hi
  [[ "$GROVE_OPENHOURS_DAYS" =~ ^([1-7])-([1-7])$ ]] || {
    echo "days '$GROVE_OPENHOURS_DAYS' is no contiguous iso range — expected e.g. '1-5'"
    return 1
  }
  lo="${BASH_REMATCH[1]}"; hi="${BASH_REMATCH[2]}"
  [[ "$lo" -le "$hi" ]] || {
    echo "days '$GROVE_OPENHOURS_DAYS' runs backward — a range wraps no week"
    return 1
  }

  [[ "$GROVE_OPENHOURS_FROM" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || {
    echo "from '$GROVE_OPENHOURS_FROM' is no HH:MM clock time"; return 1; }
  [[ "$GROVE_OPENHOURS_TILL" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || {
    echo "till '$GROVE_OPENHOURS_TILL' is no HH:MM clock time"; return 1; }
  [[ $((10#${GROVE_OPENHOURS_FROM//:/})) -lt $((10#${GROVE_OPENHOURS_TILL//:/})) ]] || {
    echo "from '$GROVE_OPENHOURS_FROM' is not before till '$GROVE_OPENHOURS_TILL'"
    return 1
  }

  [[ -f "/usr/share/zoneinfo/$GROVE_OPENHOURS_ZONE" ]] || {
    echo "zone '$GROVE_OPENHOURS_ZONE' names no file under /usr/share/zoneinfo"
    return 1
  }

  # ⚠️ `date -d` round-trips each date, so `2026-02-30` is refused, not rolled into march
  local entry day span lo hi
  for entry in "${GROVE_OPENHOURS_AROUND[@]}"; do
    [[ "$entry" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})(\ ([0-9]{2}:[0-9]{2})-([0-9]{2}:[0-9]{2}))?$ ]] || {
      echo "around '$entry' is neither 'YYYY-MM-DD' nor 'YYYY-MM-DD HH:MM-HH:MM'"
      return 1
    }
    day="${BASH_REMATCH[1]}" span="${BASH_REMATCH[2]}" lo="${BASH_REMATCH[3]}" hi="${BASH_REMATCH[4]}"
    [[ "$(date -d "$day" +%F 2>/dev/null)" == "$day" ]] || {
      echo "around '$entry' names no real date"
      return 1
    }
    [[ -z "$span" ]] && continue

    # a span sits inside the window and touches one of its edges
    [[ $((10#${lo//:/})) -lt $((10#${hi//:/})) ]] || {
      echo "around '$entry' — its span does not run forward"; return 1; }
    [[ $((10#${lo//:/})) -ge $((10#${GROVE_OPENHOURS_FROM//:/})) \
       && $((10#${hi//:/})) -le $((10#${GROVE_OPENHOURS_TILL//:/})) ]] || {
      echo "around '$entry' — its span leaves the window ${GROVE_OPENHOURS_FROM}–${GROVE_OPENHOURS_TILL}"; return 1; }
    [[ "$lo" == "$GROVE_OPENHOURS_FROM" || "$hi" == "$GROVE_OPENHOURS_TILL" ]] || {
      echo "around '$entry' — its span touches neither $GROVE_OPENHOURS_FROM nor $GROVE_OPENHOURS_TILL, so it opens an island mid-window"
      return 1
    }
  done
}

# .what = the schedule as the payload reads it
# .why  = ONE renderer, so the upsert WRITES and the verify DIFFS one text
grove_provision_5_18_openhours_schedule_render() {
  cat <<EOF
# GENERATED by: rhx grove.provision --what 5.18.openhours --mode apply
# the declaration lives in src/grove.provision/5.devtools/5.18.openhours/_.sh
# an edit here is overwritten by the next apply
OPENHOURS_DAYS=$GROVE_OPENHOURS_DAYS
OPENHOURS_FROM=$GROVE_OPENHOURS_FROM
OPENHOURS_TILL=$GROVE_OPENHOURS_TILL
OPENHOURS_ZONE=$GROVE_OPENHOURS_ZONE
OPENHOURS_AROUND="$(IFS=,; echo "${GROVE_OPENHOURS_AROUND[*]}")"
EOF
}

# .what = the role packages the gate skills come from, pinned, declared once
# .why  = the dir is never re-resolved, so a float would split two boxes on one skill
GROVE_OPENHOURS_ROLE_PKGS=(
  "rhachet-roles-ehmpathy@1.38.12"   # git.commit.uses
  "rhachet-roles-bhuild@0.21.36"     # radio.uses
)

####################################################################
# the two skill paths the cwd must carry, relative to it — ONE declaration
####################################################################
GROVE_OPENHOURS_SKILL_COMMIT=".agent/repo=ehmpathy/role=mechanic/skills/git.commit/git.commit.uses.sh"
GROVE_OPENHOURS_SKILL_RADIO=".agent/repo=bhuild/role=dispatcher/skills/radio.uses.sh"

# .what = which of THREE states is the reconciler's cwd in? whole|half|absent
# .why a state, never a boolean. it reads the installed VERSION, so a pin bump rebuilds
# stdout: whole = a git repo, both packages AT THE PIN, both gate skills on disk
#         half  = the dir exists and one of those does not hold
#         absent = never built
grove_provision_5_18_openhours_cwd_state() {
  local dir="$GROVE_OPENHOURS_CWD" spec name want have
  [[ -d "$dir" ]] || { echo absent; return 0; }
  [[ -d "$dir/.git" ]] || { echo half; return 0; }

  for spec in "${GROVE_OPENHOURS_ROLE_PKGS[@]}"; do
    name="${spec%@*}"
    want="${spec##*@}"
    have="$(jq -r '.version // empty' "$dir/node_modules/$name/package.json" 2>/dev/null)"
    [[ "$have" == "$want" ]] || { echo half; return 0; }
  done

  [[ -r "$dir/$GROVE_OPENHOURS_SKILL_COMMIT" ]] || { echo half; return 0; }
  [[ -r "$dir/$GROVE_OPENHOURS_SKILL_RADIO"  ]] || { echo half; return 0; }
  echo whole
}

grove_provision_5_18_openhours() {
  bundle.upgrade 5.18.openhours.provision.upsert
  bundle.upgrade 5.18.openhours.provision.verify
}

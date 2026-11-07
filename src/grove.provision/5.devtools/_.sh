#!/usr/bin/env bash
######################################################################
# .what = the dev toolchain — the runtimes, the clients, and the repos
#
# .why it holds no predicate
#   - node and rust apply everywhere; docker and terraform do not
#   - only each leaf knows which it is, so no answer belongs at this node
#     (`grove.env.sh` on why the `grove_env_has_*` predicates were cut)
#
# .why this list, not the directory digits, IS the dispatch order
#   - a number is a stable NAME, never a position — `5.11.usql` runs before
#     `5.10.repos` below, and `5.17.yq` runs before them both
#   - several bundles are numbered for their SUBJECT while the real dependency
#     is a tool or credential that lands later, so the swap is the correct read
#   - `5.19.op` runs SECOND: `5.12.rack` and `6.apps` both read what it places
#   - .refs = howdoes.5-devtools-dispatch-order.md — the full trace, per swap
#
# .why every install here is a BUNDLE, never a function on a roll
#   - a roll reaches only what somebody remembers to write, so a declared but
#     undriven install reads as live and is dead
#     (`rule.require.bundle-as-sole-declaration`)
#
# usage:
#   rhx grove.provision --what 5.devtools --mode apply
######################################################################

grove_provision_5_devtools() {
  bundle.upgrade 5.17.yq
  bundle.upgrade 5.19.op
  bundle.upgrade 5.1.node
  bundle.upgrade 5.2.rust
  bundle.upgrade 5.14.treesitter
  bundle.upgrade 5.3.brains
  bundle.upgrade 5.5.psql
  bundle.upgrade 5.6.aws
  bundle.upgrade 5.12.rack
  bundle.upgrade 5.4.gh
  bundle.upgrade 5.15.identity
  bundle.upgrade 5.7.terraform
  bundle.upgrade 5.8.docker
  bundle.upgrade 5.21.playwright
  bundle.upgrade 5.9.yubikey
  bundle.upgrade 5.11.usql
  bundle.upgrade 5.10.repos
  bundle.upgrade 5.13.reach
  bundle.upgrade 5.20.xvfb

  # AFTER 5.20.xvfb: xpra-server depends on xvfb, which that bundle installs from
  #   ubuntu's own repo rather than through xpra.org's
  bundle.upgrade 5.28.xpra
  bundle.upgrade 5.29.wayvnc
  bundle.upgrade 5.22.waypipe
  bundle.upgrade 5.27.vncviewer

  # it reads no key: a grove's join is the provisioner's
  #   (`rule.require.the-provisioner-joins-the-tailnet`)
  bundle.upgrade 5.23.tailscale

  # AFTER 5.23.tailscale and 5.2.rust: it reads that client's route, and cargo builds it
  bundle.upgrade 5.24.vpntray

  # AFTER 5.2.rust: cargo builds it. the kitty snapshot (`4.3.4`) runs earlier
  #   and reads it only at snap time, so a fresh box converges in one run
  bundle.upgrade 5.26.crewspace

  # 🛑 AFTER `5.12.rack` and `5.13.reach`: it reads keys through the profiles
  #   those two name and fill. any earlier, it blames a human for a key that
  #   is merely not placed yet. `5.18.openhours` reads no key, so it may follow
  bundle.upgrade 5.16.keys

  # .why AFTER 5.3.brains: its reconciler drives `rhx git.commit.uses` and
  #   `rhx radio.uses`, and `rhx` arrives with rhachet at `5.3.brains`. its
  #   verify PROBES that reach rather than assume it, so a box that cannot
  #   reach the two skills says so — instead of a timer that ticks forever
  #   over a gate that never closes
  bundle.upgrade 5.18.openhours

  # .why AFTER 5.4.gh: it allows, in the commit meter, each unset org the token gh
  #   holds can push to; a block is kept, and a local grove declines
  bundle.upgrade 5.26.commitorgs

  # .why AFTER 5.6.aws: the agent calls the aws cli that bundle installs.
  #   it reads no key from the rack: its credential is the box's own identity
  bundle.upgrade 5.24.backup

  # LAST: the crew boot gate reads this marker, so a box declares itself a work
  #   grove only once every bundle above has converged it
  bundle.upgrade 5.25.purpose
}

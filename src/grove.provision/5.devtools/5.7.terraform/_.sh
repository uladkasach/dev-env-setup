#!/usr/bin/env bash
######################################################################
# .what = terraform, via tfenv
#
# .tfenv, never terraform directly
#   - every stack pins its own version in `required_version`
#   - ⇒ one global binary cannot satisfy two stacks that disagree
#   - tfenv reads the pin per-directory and picks the matched build
#
# 🛑 .it installs EVERYWHERE. do NOT re-add a `local@*` gate
#   - terraform here applies the vpc and the ec2 boxes the groves run on, so an
#     apply's blast radius reaches past the machine that runs it
#   - ⇒ what bounds that blast radius is WHICH AWS ROLE the box may assume, and
#     a binary on the disk changes that not at all
#   - a gate on the BINARY is a proxy for a human's presence, and it fails both
#     ways (`rule.forbid.tty-as-a-proxy-for-a-human`, the same shape one axis over):
#     - it blocks `plan`, `validate`, `fmt`, `show` — every one read-only
#     - it stops no apply, since a seat that wants one fetches a release in a
#       line, which is the ad-hoc path `rule.forbid.adhoc-shell` forbids
#   - ⇒ so the gate cost the safe half and bought no safety
#
# usage:
#   rhx grove.provision --what 5.7.terraform --mode apply
######################################################################

grove_provision_5_7_terraform() {
  bundle.upgrade 5.7.terraform.provision.upsert
  bundle.upgrade 5.7.terraform.provision.verify
  bundle.upgrade 5.7.terraform.configure.upsert
  bundle.upgrade 5.7.terraform.configure.verify
}

# 🛑 .the provider cache — one copy per provider version, shared by every stack on the box
#   - with no cache, each `terraform init` downloads every provider into that dir's
#     own `.terraform/providers`, ~1G per stack
#   - 📜 measured 2026-12-03 on a cloud grove: 12.7G across 13 worktrees of one repo
#   - terraform reads `plugin_cache_dir` from `~/.terraformrc` on every launch, from any
#     shell, so the cli config file is the one home — never a per-shell env var
#   - ⚠️ `~/.terraformrc` may also carry a human's `credentials` blocks, so the upsert
#     adds its one line and never rewrites the file

# .what = the cache dir terraform should share across stacks
grove_provision_5_7_terraform_cache_dir() { echo "$HOME/.terraform.d/plugin-cache"; }

# .what = the terraform cli config file
grove_provision_5_7_terraform_rc() { echo "$HOME/.terraformrc"; }

# .what = print the plugin_cache_dir value the cli config declares, or naught
# .why  = one reader for upsert and verify, so the two cannot disagree on what counts
grove_provision_5_7_terraform_rc_cache_dir() {
  local rc; rc="$(grove_provision_5_7_terraform_rc)"
  [[ -f "$rc" ]] || return 0
  sed -n -E 's/^[[:space:]]*plugin_cache_dir[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p' "$rc" | head -n 1
}

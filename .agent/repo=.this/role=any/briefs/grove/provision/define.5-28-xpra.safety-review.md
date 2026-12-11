# define.5-28-xpra.safety-review

## .what

the safety review behind `5.28.xpra`: what xpra exposes, what the record shows, and
which control in the bundle answers each risk. every claim cites its source.

reviewed 2026-12-06 (server), 2026-12-09 (client), against xpra 7.0-r0-1 on noble.
re-review on a major version bump.

## .verdict

**safe to install, as `5.28.xpra` installs it.** xpra has a long record of real
vulnerabilities, so the verdict rests on the controls below, not on the package alone.
upstream's own default install opens a root listener on TCP 14500 and pulls in two more
listeners; this bundle permits neither.

## .the record

### .upstream fixes fast, and says so

- xpra's security policy: critical bugs "are usually fixed (if reproducible) within
  hours" — [docs/SECURITY.md](https://github.com/Xpra-org/xpra/blob/master/docs/SECURITY.md)
- synacktiv reported client flaws 2026-06-25; xpra acknowledged and pushed fixes 2026-06-26;
  5.1.6 and 6.5.1 shipped 2026-07-03 —
  [synacktiv advisory](https://www.synacktiv.com/en/advisories/multiple-vulnerabilities-in-the-xpra-client)
- upstream runs automated scans (anthropic's oss scanner, `.oss-scanner`), seccomp filters
  on untrusted-data threads by default on x86_64, and optional landlock —
  [docs/Usage/Security.md](https://github.com/Xpra-org/xpra/blob/master/docs/Usage/Security.md)

### .distro packages are the stale risk

- "Distribution packages are usually outdated and full of vulnerabilities" — SECURITY.md
- debian ships 3.1.x (bookworm 3.1.3, sid 3.1.5) —
  [debian security tracker](https://security-tracker.debian.org/tracker/source-package/xpra)
- ubuntu's cve tracker lists 0 cves for `xpra` — [ubuntu cves](https://ubuntu.com/security/cves?package=xpra).
  that is an absence of tracker entries, not of flaws: most xpra fixes carry no cve
  ("Some have been assigned CVEs, most have not" — Security.md)
- ⇒ the bundle installs from xpra.org's own repo, at a floor of 7.0

### .known issues that bear on this use

all from SECURITY.md's known-issues list unless cited otherwise:

| issue | affected | fixed in | why it matters here |
|---|---|---|---|
| peercred bypass: any local user could attach another user's session through the abstract socket | 6.3.0 – 6.3.4 | 6.3.5 ([#4686](https://github.com/Xpra-org/xpra/issues/4686)) | a grove has two seats; the abstract socket has no file mode to guard it |
| mmap confused deputy: a client could corrupt any file the server user owns | 0.10 – 6.5.2 | 6.5.3 | the server runs as camper |
| jpeg / vpx / YUV444P decoder heap overflows | 4.3 – 6.5.5 | 6.5.1 / 6.5.6 | parse of peer data |
| cross-site websocket hijack | all | 7.0 (`http-origin`) | only with a ws bind; none here |
| unvalidated peer strings (escape sequences, bidi, unbounded lists) | all | 7.0 | log and title injection |
| url-scheme handler injection: one click on an `xpra+ssh://` link runs a local command | ≤ 6.5.0 | 6.5.1 (synacktiv #2) | the handler ships in `xpra-client-gtk3` |
| unsafe `yaml.load` packet decoder (rce) | 0.14 – 4.0.x | 4.1 | historic |

## .the controls, each tied to its risk

measured on the hetzner grove, 2026-12-06:

| risk | control in `5.28.xpra` | evidence |
|---|---|---|
| `xpra.socket` listens on TCP 14500 as root; the postinst enables AND starts it on first install | mask all four units BEFORE `apt install` | postinst log: "Failed to preset unit … xpra.socket is masked", then "a disabled or a static unit". a 5 Hz sampler on :14500 through the install: 0 lines |
| the handoff named two units; the package ships four | mask `xpra.socket`, `xpra.service`, `xpra-encoder.socket`, `xpra-encoder.service` | `systemctl is-enabled` → `masked` ×4 |
| recommends pull in `xpra-html5` (web listener) and `cups-daemon` (print listener) | `--no-install-recommends` | 9 packages installed; neither listener present |
| abstract socket `@xpra/<display>`: no file mode guards it | `bind = noabstract` in each seat's `xpra.conf` | default session: `@xpra/207` present. with the config: absent; session still reached at `/run/user/1001/xpra/207/socket` |
| the `xpra` group grants `/run/xpra` | verify: the group has no members | `xpra:x:111:` — empty; `id camper` lists no xpra |
| `xpra://` link handler (one-click rce before 6.5.1) | server: `xpra-client-gtk3` forbidden; only `xpra-client` (cli, no `.desktop`) installed | the gtk3 package carries `xpra.desktop`; `xpra-client` ships none |
| the client's handlers: `xpra.desktop` claims 14 schemes (`xpra+ssh` included), `xpra-launcher.desktop` opens `*.xpra` session files, which name their own ssh command | both roles: `/etc/dpkg/dpkg.cfg.d/xpra-no-handlers` path-excludes both `.desktop` files and the mime xml, written BEFORE any install. a user-level override is not enough: xdg-utils' fallback scan reads system `.desktop` files directly | 2026-12-09: `xpra-client-gtk3` installed under the exclude on the grove — the three files absent, `xpra-gui.desktop` present (the unpack ran), `mimeinfo.cache` and `globs2`: 0 xpra lines; then removed |
| client options that reach the laptop: files, urls, print, audio, webcam, clipboard, mmap, remote log (7.0 default `both`) | client seat config: each off; clipboard `to-client` only | `xpra showconfig` on 7.0: every option name read before use |
| a client install pulls a server | client set measured: `xpra-client-gtk3` + `xpra-codecs`, no recommends → no `xpra-server`, `xpra-x11`, or `xpra-html5`; `xpra-server` forbidden on the client; units masked on both roles anyway | `apt-get --simulate`, 2026-12-09 |
| an unpinned third-party repo replaces a distro package of the same name, postinst as root. xpra.org serves 23 names; `xpra` and `xserver-xorg-video-dummy` overlap ubuntu | `/etc/apt/preferences.d/xpra`: `xpra-*` at 500, every other xpra.org package at 100; written before the source | 2026-12-11: xpra.org's NEWER `xserver-xorg-video-dummy 1:0.4.1-3` at 100 loses to ubuntu's `1:0.4.0` at 500; xpra-server at 500 |
| old builds without the 7.0 fixes | version floor 7.0 in the verify | `xpra-server 7.0-r0-1` |
| a swapped repo key would sign every future package | key pinned by fingerprint, set equality on primaries; source text rendered in this repo, never fetched | below |
| far-end features reach the box: files, print, urls, audio, webcam, clipboard | seat config: each off; clipboard `to-client` only | `xpra.conf` in the bundle |
| a session with a live viewer opens a port | verify reads every tcp/udp listener | "no xpra listener with a session live" |
| apparmor | none needed | kernel log, 40 min over install + two sessions: 0 `apparmor="DENIED"` |

## .the key pin

primary `B4993B57323148E37977E5D873254CAD17978FAF`, uid `Xpra`, rsa4096,
created 2023-06-10. two independent channels agree:

1. the xpra repo — [docs/_data/downloads.yml](https://github.com/Xpra-org/xpra/blob/master/docs/_data/downloads.yml)
   names this fingerprint for the package key, and SECURITY.md calls it "the same as the
   one used for [package] signatures"
2. [keyserver.ubuntu.com](https://keyserver.ubuntu.com/pks/lookup?search=0xB4993B57323148E37977E5D873254CAD17978FAF&op=index&fingerprint=on)
   — same fingerprint, same uid, same creation date

the served `https://xpra.org/xpra.asc` carries exactly that one primary.

⚠️ `downloads.yml` also lists a short id `F18AD6BB`. it does not match this fingerprint:
it is the retired sha1-signed key `0x18ADB31CF18AD6BB`
([#3446](https://github.com/Xpra-org/xpra/issues/3446)). never pin it.

## .what remains, and who owns it

- **the viewer's client.** synacktiv's flaws are client-side: a rogue server, or one link,
  reached rce on a client before 5.1.6 / 6.5.1. `5.28.xpra`'s client role installs 7.0+ on
  `local@unix` with the hardened profile and no handler files. the grove trusts the client
  only as far as the client trusts the grove: a compromised grove is the rogue server, so
  the floor and the off-by-default channels are what bound it
- **osv.dev is blind to xpra.** `rhx vulns.search --name xpra` returns 0 records in Debian,
  Ubuntu, and PyPI: xpra.org publishes on its own site alone. a re-review reads
  SECURITY.md, never the scan
- **a compromised session app.** per xpra's own threat case, a hostile app inside the
  session can capture every keystroke and frame the viewer sends (Security.md, "malicious
  clients and servers"). the browser in the session is the app; credentials typed into it
  are visible to it, as they would be on any screen
- **upstream's postinst may change.** the mask-before-install order is safe only while the
  postinst respects an admin mask. the verify catches a live listener after the fact

## .sources, read 2026-12-06

- https://github.com/Xpra-org/xpra/blob/master/docs/SECURITY.md
- https://github.com/Xpra-org/xpra/blob/master/docs/Usage/Security.md
- https://github.com/Xpra-org/xpra/blob/master/docs/_data/downloads.yml
- https://github.com/Xpra-org/xpra/blob/master/docs/Download/Linux.md
- https://github.com/Xpra-org/xpra/issues/4686
- https://github.com/Xpra-org/xpra/issues/3446
- https://www.synacktiv.com/en/advisories/multiple-vulnerabilities-in-the-xpra-client
- https://security-tracker.debian.org/tracker/source-package/xpra
- https://ubuntu.com/security/cves?package=xpra
- https://keyserver.ubuntu.com — index for `0xB4993B57323148E37977E5D873254CAD17978FAF`
- `xpra-server_7.0-r0-1_amd64.deb` from https://xpra.org/dists/noble — its postinst,
  units, and `/etc/xpra/conf.d/`, read with `dpkg-deb`

## .see also

- `rule.require.verify-binary-downloads` — the pin pattern
- `rule.forbid.unchecked-dependency-vulns` — why the floor
- `define.invariant.local-grove-is-outbound-only` — the no-listener stance this extends

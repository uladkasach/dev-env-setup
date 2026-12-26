# F1 — who writes the capacity drop-in

## .the fork
- (a) this repo's `2.3.ssh` bundle writes a separate drop-in with `MaxSessions` + `MaxStartups`, from the ground seat, on every apply
- (b) infra (`ahbode/infrastructure`) adds the two keys to its own `00-grove.conf` (hetzner) / `99-grove.conf` (ec2)

## .taken = (a)
- the wish asks for it "through the declared provision" of this repo
- the boundary test in `rule.require.the-provisioner-joins-the-tailnet` routes a step to infra only when it needs the admin keyrack or root ONCE per machine. this needs root on every apply, which the ground seat has, so a bundle here may own it
- one writer per keyword: infra keeps auth (`AllowUsers`, `PasswordAuthentication`, `PermitRootLogin`, the camper Match); this repo owns capacity. no file has two writers

## .rework = clean
(b) would delete the upsert and keep the verify unchanged. no caller hardens against (a).

## .confidence = 80%, why not higher
the wish says "the drop-in the provision writes" — read 2026-11-29, this repo writes no sshd config at all (`2.3.ssh/provision.verify.sh:120`), and infra's hetzner bootstrap writes `00-grove.conf` and deletes `99-grove.conf`. so the wish's premise is off by one owner; the wisher may have meant infra's file.

## .where
`src/grove.provision/2.shell/2.3.ssh/`

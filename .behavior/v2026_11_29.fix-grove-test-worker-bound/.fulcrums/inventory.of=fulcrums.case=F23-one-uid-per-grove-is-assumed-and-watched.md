# F23 — one uid per grove is assumed and watched, not enforced box-wide

- fork: anchor the bound box-wide (a system slice and a lock dir every uid shares), or assume every crew runs as one uid and surface a second uid's bound
- taken: assume it, as `a001-every-crew-on-a-grove-runs-as-one-uid`; the verify fails on a second uid's live `test.slice`
- why:
  - a box-wide anchor needs root, and the bundle is a per-seat apply with no sudo
  - the crews on a grove run under the one camp home, and a live read on this grove found no second uid
  - a monitor that reads the break itself (a second uid's live runs) is the earliest enforcement a per-seat bundle can own
- rework: clean — a new system-slice bundle could take the anchor later; the per-uid slots would read from it, with no change to a crew's door
- confidence: 85%. low because the uid a crew runs as is set by the provisioner and the crew boot, which this repo does not own, and the monitor fires only at the next plan or apply
- where: `1.6.8.testbound/provision.verify.sh`, `_.sh` · `grove_provision_1_6_8_testbound_other_uid_slices`; raised as i005 r11 blocker.1

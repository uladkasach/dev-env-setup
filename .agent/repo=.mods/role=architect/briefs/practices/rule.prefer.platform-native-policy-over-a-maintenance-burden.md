# rule.prefer.platform-native-policy-over-a-maintenance-burden

## .what

where the platform enforces a policy itself, declare it there. do not build a process you then must run, watch, and keep alive.

a declared policy (a lifecycle rule, a ttl, a constraint, a retention setting) runs inside the platform, with no deploy, no schedule, and no failure for us to page on. a process (a cron, a lambda, a sweeper) is code we own forever.

## .why

- a process fails quiet: a cron that stops leaves no error, only a slow drift
- a process needs a deploy, credentials, logs, alarms, and an owner
- the platform's own mechanism is tested at a scale no process of ours will reach

## .the test

> once this ships, what must keep work for it to keep its promise?

- naught past the platform → a declared policy. prefer it
- a process of ours → can the platform express the policy, perhaps with a change to what we write (a tag, a field)? try that first

## .examples

### 👎 a maintenance burden

- a scheduled lambda lists the backup bucket each night and deletes old copies
- a nightly job cancels tentative surf reservations past their expiry

### 👍 a platform-native policy

- each object carries a tier tag; bucket lifecycle rules delete or archive by tag
- each tentative reservation carries an expiry the reservation platform enforces

## .the caveat

a declared policy is code too: version it, review it, and test what it matches. the cost is far lower, not zero.

## .enforcement

- a process built for a policy the platform could declare = **nitpick**

## .see also

- `rule.require.find-what-you-can-delete` — a process not built is the cheapest one
- `rule.forbid.identity-shaped-by-a-filter` — fit the policy to the platform without a bent identity

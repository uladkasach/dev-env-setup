# gotcha: a frozen pointer with live clicks wants the touchpad toggle, not a reset

## .what

the builtin touchpad no longer moves the pointer, yet a click still registers. the
fix is the desktop's touchpad toggle: switch the touchpad **off, then on**. the
pointer tracks again at once.

⇒ **first move, always: off, then on.** it costs two seconds and needs no root.

## .the measurement — 2026-12-20, the laptop

- pointer frozen in one spot; clicks registered; no lag anywhere else
- `rhx input.touchpad.probe`: the kernel had the device (`VEN_04F3:00 04F3:3242`,
  `/dev/input/event5`); the kernel log had no i2c or hid error in two hours
- `rhx input.touchpad.refresh --mode apply`: the hid unbind + rebind ran, the
  device came back on `event5` — and the pointer **still** did not move
- the touchpad toggle, off then on: the pointer tracked again

## .what this rules out, and what it does not

| suspect | verdict |
|---|---|
| dead hardware | out — clicks arrive over the same device, and the toggle fixed it |
| the kernel lost the device | out — enumerated, and the rebind re-created it |
| cpu or memory starvation | out — no lag anywhere; starvation slows every input, not motion alone |
| the compositor's record of the device | **likely** — the toggle makes the desktop re-apply it |

⚠️ the mechanism is unproven. a touchpad turned fully off drops clicks too, so the
pad was not simply off. what the toggle reset is a guess; the cure is measured.

## .the order, next time

| symptom | first | then |
|---|---|---|
| motion dead, clicks live | toggle the touchpad off, then on | `rhx input.touchpad.refresh --mode apply` |
| motion and clicks both dead | `rhx input.touchpad.refresh --mode apply` | the toggle |
| the pause returns again and again | `rhx machine.diagnose.churn` | — |

## .see also

- `input.touchpad.probe` — whether the kernel has the device
- `input.touchpad.refresh` — the hid rebind; it names this toggle first
- `rule.prefer.pkexec-for-the-password-ask` — how the refresh asks for root

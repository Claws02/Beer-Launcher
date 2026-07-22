# 05 · Findings & Recommendations

> Honest engineering assessment of the concept after quantitative modeling —
> tiered by what's realistic, what's a stretch, and what needs to change. Devil's
> advocate included where it earns its place.

---

## Finding 1 — The friction shuttle drive throws away half the energy ⚠️ **[biggest issue]**

A flywheel that friction-drives the shuttle **from rest** is a Coulomb clutch, and a
clutch launch is capped at **50 % efficiency** regardless of flywheel size:

$$\eta_{slip}=\frac{1-\delta}{2-\delta}\le\tfrac12$$

At the baseline 20 % droop it's **44 %**, and stacking the shuttle-body KE (also
braked away) drops **wall-to-can efficiency to ~17 %**. The report's architecture
("flywheels contact the shuttle drive surfaces") *is* this clutch.

**Why it matters:** this ~2× penalty propagates straight down the chain — 2× flywheel
inertia, 2× motor energy, 2× battery draw, 2× reload time.

**Recommendation — the single highest-value change:** move from a **pure friction
drive** toward a **speed-matched / positive drive** for the shuttle:
- a **timing-belt or rack** positive drive from the same motor, with the flywheel as
  a parallel energy buffer, **or**
- a **CVT / profiled cam** so the drive-surface speed tracks the shuttle speed and
  gross slip never occurs.

Modeled effect (toggle it live in the console): efficiency 17 % → **32 %**, flywheel
mass 7.8 → **4.1 kg**, motor demand and battery current roughly halved.

*Devil's advocate:* friction drive is mechanically simpler and self-limiting (it
can't over-force the shuttle). For a **first bench prototype at short range**, the
slip loss is cheap (we have ~9,500 shots of margin), so **build V1 with friction**,
measure the real $\mu$ and slip, then decide if positive drive earns its complexity.
The finding is not "friction is wrong for V1" — it's "friction cannot be the
production drive if efficiency or reload speed ever matters."

---

## Finding 2 — Direct rim contact forces a heavy, slow flywheel

Because the rim contacts the shuttle 1:1, **rim speed is locked to the launch speed**
(~12.8 m/s). Low surface speed = low specific energy, so the wheel must be **heavy
(7.8 kg)** and turns slowly (**1226 RPM**) to store its energy.

**Recommendation:** put a **small drive roller on the flywheel shaft** (a reduction).
The flywheel then spins faster — storing the same energy with **~1/G²** the inertia —
while the *contact* speed stays matched to the shuttle. Modeled: a G=3 roller drops
flywheel mass from 7.8 kg to **<1 kg** for the same launch. This is nearly free
(one extra roller) and compounds with Finding 1.

⚠️ *Re-check containment* ([04](04_safety_failure_modes.md)) whenever RPM rises — a
3× faster wheel has 3× the rim speed. Still far below burst, but the analysis must
be re-run.

---

## Finding 3 — The launcher is easy; the aiming is the hard part ✅/⚠️

Getting a can to 10 m needs a **trivial 10.3 m/s**; even 20 m is 14.7 m/s. The
mechanical launch is *not* the engineering challenge. The challenge — and the
product-liability exposure — is **hitting a moving person's hands**:
- UWB outdoor accuracy is typically **±10–30 cm**, degraded by multipath and body
  blocking; that's a large error at the catch point.
- **Wind** on a light can materially bends the trajectory.
- Release dynamics (spin, tumble) scatter the arrival point and drag.

**Recommendation:** treat **targeting + corridor safety as the core R&D**, not the
launcher. Budget UWB characterization (Stage 7) and wind/foam bench work early;
these, not motor power, decide whether the product is viable and safe.

---

## Finding 4 — g-load, not launch power, is the beverage constraint ⚠️

Design g-load is **9 g over 117 ms**. Whether that over-foams a carbonated can is
**unknown until bench-tested** and is the #1 thing a user would actually complain
about. Lever available: **rail length** — 0.6 m → 1.0 m drops it to ~5 g.

**Recommendation:** make the acceleration stroke as long as packaging allows, and
run the Stage-4 foam-vs-g test **before** committing rail length.

---

## Finding 5 — The battery and motor are comfortably sized ✅

At ~137 J/shot the 360 Wh pack delivers **~9,500 launches** and peak currents are
**1–4 A** — the pack is limited by BMS/peak/mechanical protection, not energy. A
**smaller, lighter pack** (≈180 Wh) still gives a full day. The 500–750 W motor is
justified only as peak/reload headroom; the 10 m/4 s baseline needs **~46 W average**.

**Recommendation:** don't over-buy the pack. Size it from *actuator + camera +
runtime* loads once those are known, and pick the motor from the **fastest reload +
longest range** you actually want, not from the launch instant.

---

## Viability verdict (tiered)

| | Assessment |
|---|---|
| ✅ **Realistic** | The core physics works with wide margin. Velocities, RPM, energy, and battery are all modest and safe. A V1 that reliably launches a can to a fixed distance is clearly achievable. |
| ⚠️ **Stretch** | Consistent, *catchable, safe* delivery to a **moving** person outdoors — UWB accuracy + wind + release scatter are unsolved and are the real program risk. Foam-vs-g is an unknown that could constrain the whole envelope. |
| ⛔ **Not viable as-is** | Unrestricted 360° autonomous launching near bystanders without a certified target-safety function. Keep the restricted-envelope, human-supervised posture until the safety case is built. |

## Recommended V1 prototype (aligns with report Sec. 35)

One fixed launcher, one fixed angle, **manual** distance input, one motor, two
flywheels, one shuttle, linear rail, encoders, ESP32, E-stop, 36 V pack — **built
with the simple friction drive**, instrumented to measure the real $\mu$, slip, drag,
and foam-vs-g. That data calibrates the digital twin and settles Findings 1, 2, and 4
with numbers instead of estimates.

## IP / disclosure flag

Several report Sec. 37 items (target-position→launch-parameter automation;
gravity-feed+launcher integration; shuttle non-sidewall release; closed-loop
self-calibrating launch) are plausibly novel **subject matter**. If any exceeds an
existing provisional filing, note the **12-month clock** and get an attorney
prior-art + patentability review **before public disclosure or licensee outreach**.
*I'm not a lawyer — this is a timing flag, not legal advice.*

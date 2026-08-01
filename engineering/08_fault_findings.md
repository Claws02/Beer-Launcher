# 08 · Fault Findings — What Breaks, and the Design Changes That Fix It

> Quantitative fault study of the V1 baseline. Every number here is computed in
> `python/fault_analysis.py` from the V1 model's own `results.json`, so the fault
> analysis can never silently drift from the design it is analysing.
>
> **Bottom line:** the concept is sound, but the baseline has **four independent
> fault paths that all produce the same failure — the can lands short** — and at
> the current 0.6 m rail the machine has *no way to detect it before releasing*.
> Three design changes close all four.

---

## ⛔ FAULT 1 — The traction cliff (the dominant fault)

The friction drive has two regimes, and the boundary is sharp:

- **Above a critical μ:** the shuttle locks up to the flywheel surface before the
  rail ends. Exit velocity = **10.28 m/s, set by RPM and completely independent of
  μ.** Robust. This is the regime the V1 model assumed.
- **Below it:** the rail runs out before lock-up. Exit velocity becomes
  **traction-limited** — it falls with μ, and the shot goes short.

| | |
|---|---|
| Lock-up speed $v_c=\frac{M}{M+m}v_{surf}$ | **10.28 m/s** (μ-independent) |
| Lock-up distance at nominal μ=0.85 | 0.481 m of the 0.6 m rail |
| **Critical μ** | **0.68** |
| **Friction margin** | **only 20 %** |

![Traction cliff](../docs/figures/fig11_traction_cliff.png)

### Why this is serious: the product lives on beaches and pool decks

| Drive-surface condition | μ | Exit velocity | **Lands at** | Error |
|---|---:|---:|---:|---:|
| Clean, dry | 0.85 | 10.28 m/s | 10.0 m | +0.0 m ✅ |
| Dusty | 0.60 | 9.64 m/s | 8.8 m | **−1.2 m** ⚠️ |
| Damp / morning condensation | 0.45 | 8.34 m/s | 6.6 m | **−3.4 m** ⛔ |
| Wet + sand | 0.30 | 6.80 m/s | 4.3 m | **−5.7 m** ⛔ |

A damp drive surface — condensation on a cool morning, a splash from the pool — puts
the can **3.4 m short**. Sand and water put it at **4.3 m instead of 10 m**, which is
squarely where *other people* are sitting.

> **The failure is one-sided: this machine never throws long, it throws short.**
> Short is the dangerous direction, because that is the space between the launcher
> and the intended recipient — where bystanders, children, and pets are.

---

## ⛔ FAULT 2 — Accuracy: exit velocity dominates everything

Monte Carlo (6,000 shots) with realistic error on UWB, wind, drag, mass, control,
and drive slip:

| Scenario | Median miss | 95th pct | Within 0.5 m (hands) | Within 1.0 m (a step) |
|---|---:|---:|---:|---:|
| A · open-loop, calm | 0.30 m | 0.95 m | **78 %** | 96 % |
| B · open-loop, breezy | 0.32 m | 1.07 m | 76 % | 94 % |
| C · **closed-loop + wind sensing** | **0.24 m** | **0.79 m** | **86 %** | **99 %** |

![Accuracy Monte Carlo](../docs/figures/fig12_accuracy_montecarlo.png)

Note the **one-sided left tail** in A and B — that is Fault 1 firing. The core is
tight; the tail is the traction cliff throwing short.

![Sensitivity tornado](../docs/figures/fig13_sensitivity_tornado.png)

**This corrects an assumption from the V1 review.** I previously said wind and
targeting dominate. They don't:

| Error source | Downrange effect |
|---|---:|
| **Exit velocity ±3 %** | **±0.60 m** ← dominant, 2× the next term |
| UWB range ±0.3 m | ±0.30 m |
| Head/tailwind ±3 m/s | ±0.22 m |
| Drag CdA ±25 % (tumble) | ±0.08 m |
| Elevation ±1° | ±0.07 m |
| Can mass ±8 % | ±0.03 m ← **irrelevant** |

Two consequences:
1. **Exit-velocity precision is the accuracy budget.** Everything else is secondary.
   Fault 1 and Fault 2 are therefore *the same fault*.
2. **Can mass doesn't matter** (±0.03 m) — because in the locked-up regime velocity
   is set by RPM, not by mass. Nice property: no need to detect can brand or fill.
   *(It only stays true while lock-up is achieved — another reason to protect μ margin.)*

---

## ⚠️ FAULT 3 — Slip heating degrades μ, which feeds Fault 1

The 64 J of slip loss per shot goes into the drive tyre contact patch.

| Fire rate | Tyre ΔT above ambient |
|---|---:|
| 1 shot / 4 s (design reload) | **20 K** ✅ |
| 1 shot / 1.4 s | 55 K (≈80 °C on a warm day) ⚠️ |
| 1 shot / 1 s | **80 K** ⛔ polyurethane softens |

![Thermal duty](../docs/figures/fig14_thermal_duty.png)

**This is a self-reinforcing failure loop:** rapid fire → hot tyre → μ falls →
traction cliff → short throws, *and* more slip energy → hotter. The design reload of
4 s is safe; a "rapid fire" party mode is not, unless the drive is changed.

**Fix:** a tyre temperature sensor feeding a duty-cycle limiter — or remove the root
cause by adopting the positive drive (12 J/shot instead of 64 J).

---

## ⛔ FAULT 4 — Motor Kv sized at nominal voltage → short throws on a half-empty battery

A 10s Li-ion pack runs **42 V full → 30 V empty**. PMSM speed capability scales with
bus voltage. If Kv is chosen so the motor *just* reaches 1226 RPM at the nominal
36 V, it **cannot reach commanded speed below ~54 % state of charge**.

![Battery sag](../docs/figures/fig15_battery_sag.png)

Result: the launcher throws progressively shorter as the battery drains — the same
one-sided "lands short" signature, and one that would be maddening to diagnose in the
field because everything else reads healthy.

**Fix (free, if done now):** size motor Kv at the **minimum** pack voltage (30 V),
giving ~20 % speed headroom at nominal. This is a component-selection decision that
is nearly impossible to change later.

---

## ⚠️ FAULT 5 — The braking load nobody budgets

The shuttle carries **31.6 J** that must be dumped *every cycle*.

| Brake stroke | Shuttle deceleration |
|---|---:|
| 10 cm | **54 g** |
| 15 cm | 36 g |
| 25 cm | 22 g |

![Brake fatigue](../docs/figures/fig16_brake_fatigue.png)

At thousands of cycles per day this is a **fatigue and bearing-life** problem, and
wear on the rail and drive surfaces **shifts μ over time** — feeding Fault 1 again.

Also: a **dry-fire** (can-detect stuck true, no can loaded) reduces moving mass to
0.6 kg, so the shuttle exits *faster* (11.1 m/s) with **~16 % more energy into the
brake** than the design case. **Size the brake for the dry-fire case, not the nominal
case.**

---

## ✅ THE FIX: three changes that close all five faults

### 1. Lengthen the acceleration rail 0.6 m → 0.9 m  ⭐ *highest value*

This one change does three things at once:

| | 0.6 m (baseline) | **0.9 m (recommended)** |
|---|---:|---:|
| Lock-up achieved down to μ = | 0.68 (20 % margin) | **0.60 (29 % margin)** |
| Verify window at nominal μ=0.85 | 11.6 ms | **40.8 ms** |
| Verify window at degraded μ=0.68 | **0 ms** | **29.0 ms** |
| Verify window at dusty μ=0.60 | **0 ms** | **21.2 ms** |
| Can g-load | 9.0 g | **6.0 g** (foam margin) |

**The perverse property of the 0.6 m rail:** it offers 11.6 ms of verify window
*only when nothing is wrong*. The moment μ degrades below 0.68 — which is exactly
the fault you are trying to catch — lock-up consumes the entire rail and the window
**collapses to zero**. The safety check disappears precisely when it is needed.

At 0.9 m the window is 21–41 ms across the whole realistic μ range: comfortably
enough for a solenoid-actuated release inhibit (5–20 ms).

### 2. Closed-loop exit velocity with an **abort-capable release**

Measure shuttle velocity with the linear encoder in the verify window. If it is
outside tolerance → **inhibit release and brake with the can retained.**

This converts every one of Faults 1, 3, and 4 from *"throws a can short at a
bystander"* into *"no throw, fault light."* It is the single most valuable safety
feature available, and it is only possible if change #1 is made first.

### 3. Seal the drive surfaces, and size motor Kv at 30 V

- **Shroud/seal the rail and drive surfaces** against sand and water. This is a
  beach/pool product; contamination is an *operating condition*, not an anomaly.
- **Kv at minimum pack voltage** (Fault 4) — a purchasing decision, effectively free
  now and expensive later.

### Also worth doing
- **Lighter shuttle** (0.6 → 0.3 kg): 31 J of every launch is spent accelerating the
  shuttle and then thrown away as brake heat. Lighter shuttle = more efficiency, less
  brake energy, less fatigue.
- **Tyre temperature sensor** + duty-cycle limiter (Fault 3).
- **Independent overspeed detection** — see [07](07_electrical_fault_analysis.md),
  where a closed speed loop on a faulty encoder causes *runaway*, not slowdown.

---

## Revised risk register

| Risk | V1 assessment | **After fault analysis** |
|---|---|---|
| Drive slip | efficiency problem | ⛔ **accuracy + safety problem** (throws short at bystanders) |
| Accuracy | "UWB and wind dominate" | ⛔ **exit velocity dominates** — 2× everything else |
| Can g-load / foam | 9 g, unknown risk | ⚠️ real but *improved to 6 g free* by the rail change |
| Flywheel containment | benign at 12.8 m/s | ✅ still benign — **but re-check if geared RPM rises** |
| Battery capacity | ~9,500 shots, oversized | ✅ confirmed — **but Kv sizing is a live fault** |
| Thermal | "not first-order" | ⚠️ **duty-cycle limited** by tyre heating |
| Brake / fatigue | not analysed | ⚠️ **new** — 36 g/cycle, >10⁴ cycles/day, drives wear→μ drift |

## What still cannot be answered without hardware

These are **bench measurements**, not modelling questions, and the V1 prototype
should be instrumented specifically to close them:

1. **Real μ** of the chosen tyre/shuttle pair — clean, dusty, damp, sandy. This single
   curve validates or destroys Fault 1's numbers.
2. **Foam vs. g and vs. release jerk.** My earlier doc over-weighted steady g;
   agitation and the release/catch transient are more plausible foam drivers than a
   smooth 6–9 g ramp. Test all three separately.
3. **UWB accuracy outdoors *with the motor running*** — the noise-floor question in
   [07](07_electrical_fault_analysis.md).
4. **Tyre temperature rise** vs. the lumped model above (h≈32 W/m²K is an estimate).
5. **Wear rate** of drive surfaces over 10⁴ cycles, and how μ drifts with it.
